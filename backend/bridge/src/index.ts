// Bridge MQTT <-> Supabase.
//
//  ESP32 --telemetry/status/ack/state--> broker --> bridge --> Supabase (tabel)
//  App/Web --insert device_commands--> Supabase --realtime--> bridge --set--> broker --> ESP32

import { randomUUID } from 'node:crypto';
import mqtt from 'mqtt';
import { createClient } from '@supabase/supabase-js';

import { bridgeConfig, log, logError } from './config.js';
import {
  parseJsonObject,
  parseTopic,
  topicsFor,
  type DeviceId,
  type SetMessage,
  type Subsystem,
} from './topics.js';

const config = bridgeConfig();
const topics = topicsFor(config.houseId);

const supabase = createClient(config.supabaseUrl, config.supabaseServiceRoleKey, {
  auth: { persistSession: false, autoRefreshToken: false },
});

/** Kunci telemetri yang disimpan ke riwayat grafik: nama parameter & satuan. */
const HISTORY_SERIES: Record<Subsystem, Record<string, [name: string, unit: string]>> = {
  parking: { slots_used: ['Slot Terisi', 'mobil'] },
  laundry_light: {
    temperature: ['Suhu Udara', '°C'],
    humidity: ['Kelembapan Udara', '%'],
  },
  safety: { gas_ppm: ['Kadar Gas', 'ppm'] },
  energy: {
    battery_pct: ['Kapasitas Baterai', '%'],
    solar_voltage: ['Tegangan Panel Surya', 'V'],
  },
};

interface CommandRow {
  id: string;
  device_id: DeviceId;
  target_active: boolean | null;
  target_auto_mode: boolean | null;
  status: string;
  created_at: string;
}

// ---------------------------------------------------------------------------
// Utilitas
// ---------------------------------------------------------------------------

/** Menjalankan tugas dengan kunci yang sama secara berurutan (hindari balapan tulis). */
const queues = new Map<string, Promise<unknown>>();
function serialize(key: string, task: () => Promise<void>): Promise<void> {
  const previous = queues.get(key) ?? Promise.resolve();
  const next = previous.catch(() => undefined).then(task);
  queues.set(key, next);
  void next.finally(() => {
    if (queues.get(key) === next) queues.delete(key);
  });
  return next;
}

const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

function nowIso() {
  return new Date().toISOString();
}

function primitiveEntries(data: Record<string, unknown>) {
  return Object.fromEntries(
    Object.entries(data).filter(
      ([, v]) => typeof v === 'number' || typeof v === 'boolean' || typeof v === 'string',
    ),
  );
}

// ---------------------------------------------------------------------------
// ESP32 -> Supabase
// ---------------------------------------------------------------------------

const lastHistoryAt = new Map<Subsystem, number>();

async function handleTelemetry(subsystem: Subsystem, data: Record<string, unknown>) {
  const { data: row, error: readError } = await supabase
    .from('subsystems')
    .select('readings')
    .eq('type', subsystem)
    .single();
  if (readError) throw readError;

  const readings = { ...(row.readings as Record<string, unknown>), ...primitiveEntries(data) };
  const { error: updateError } = await supabase
    .from('subsystems')
    .update({ readings, is_online: true, last_seen_at: nowIso() })
    .eq('type', subsystem);
  if (updateError) throw updateError;

  const now = Date.now();
  const last = lastHistoryAt.get(subsystem) ?? 0;
  if (now - last < config.historyIntervalSeconds * 1000) return;

  const rows = Object.entries(HISTORY_SERIES[subsystem])
    .filter(([key]) => typeof data[key] === 'number' && Number.isFinite(data[key]))
    .map(([key, [parameterName, unit]]) => ({
      subsystem,
      parameter_name: parameterName,
      unit,
      value: data[key] as number,
    }));
  if (rows.length === 0) return;

  const { error: historyError } = await supabase.from('sensor_readings').insert(rows);
  if (historyError) throw historyError;
  lastHistoryAt.set(subsystem, now);
}

async function handleStatus(subsystem: Subsystem, payload: Buffer) {
  const text = payload.toString('utf8').trim().toLowerCase();
  if (text !== 'online' && text !== 'offline') {
    log(`[status] payload tidak dikenal untuk ${subsystem}: "${text}"`);
    return;
  }
  const online = text === 'online';
  const patch = online ? { is_online: true, last_seen_at: nowIso() } : { is_online: false };
  const { error } = await supabase.from('subsystems').update(patch).eq('type', subsystem);
  if (error) throw error;
  log(`[status] ${subsystem} ${text}`);
}

function devicePatch(data: Record<string, unknown>) {
  const patch: { is_active?: boolean; is_auto_mode?: boolean } = {};
  if (typeof data.active === 'boolean') patch.is_active = data.active;
  if (typeof data.auto_mode === 'boolean') patch.is_auto_mode = data.auto_mode;
  return patch;
}

async function handleAck(device: DeviceId, data: Record<string, unknown>) {
  const commandId = typeof data.command_id === 'string' ? data.command_id : null;
  if (!commandId || !UUID_PATTERN.test(commandId)) {
    log(`[ack] ${device}: command_id tidak ada atau tidak valid, diabaikan`);
    return;
  }
  // Ack hanya sah dari topik perangkat pemilik perintah: dengan izin topik per
  // kredensial di broker, ESP32 parkir tidak bisa meng-ack perintah lampu.
  const { data: command, error: commandError } = await supabase
    .from('device_commands')
    .select('id')
    .eq('id', commandId)
    .eq('device_id', device)
    .maybeSingle();
  if (commandError) throw commandError;
  if (!command) {
    log(`[ack] ${device}: perintah ${commandId} bukan milik perangkat ini, diabaikan`);
    return;
  }
  clearCommandTimer(commandId);

  // Status dari ESP32 adalah kebenaran fisik, jadi selalu diterapkan
  // (termasuk ack yang datang terlambat setelah perintah ditandai gagal).
  const patch = devicePatch(data);
  if (Object.keys(patch).length > 0) {
    const { error } = await supabase.from('devices').update(patch).eq('id', device);
    if (error) throw error;
  }

  const ok = data.ok !== false;
  const { error } = await supabase
    .from('device_commands')
    .update({
      status: ok ? 'success' : 'failed',
      completed_at: nowIso(),
      error: ok ? null : typeof data.error === 'string' ? data.error : 'Perangkat menolak perintah',
    })
    .eq('id', commandId)
    .eq('status', 'sending');
  if (error) throw error;
  log(`[ack] ${device} ${commandId} ${ok ? 'berhasil' : 'gagal'}`);
}

async function handleState(device: DeviceId, data: Record<string, unknown>) {
  const { data: current, error: readError } = await supabase
    .from('devices')
    .select('is_active, is_auto_mode, action_on_label, action_off_label')
    .eq('id', device)
    .single();
  if (readError) throw readError;

  const patch = devicePatch(data);
  const changed =
    (patch.is_active !== undefined && patch.is_active !== current.is_active) ||
    (patch.is_auto_mode !== undefined && patch.is_auto_mode !== current.is_auto_mode);
  if (!changed) return;

  const { error: updateError } = await supabase.from('devices').update(patch).eq('id', device);
  if (updateError) throw updateError;

  if (data.source === 'auto' && patch.is_active !== undefined && patch.is_active !== current.is_active) {
    const label = patch.is_active ? current.action_on_label : current.action_off_label;
    const { error: logError_ } = await supabase.from('device_commands').insert({
      device_id: device,
      target_active: patch.is_active,
      target_auto_mode: true,
      command_label: `${label} (Otomatis)`,
      status: 'success',
      actor: 'Otomatisasi Sistem',
      completed_at: nowIso(),
    });
    if (logError_) throw logError_;
  }
  log(`[state] ${device} ${JSON.stringify(patch)} (${String(data.source ?? 'tanpa sumber')})`);
}

// ---------------------------------------------------------------------------
// Supabase -> ESP32 (perintah)
// ---------------------------------------------------------------------------

const commandTimers = new Map<string, NodeJS.Timeout>();
/** id perintah yang sudah dikirim -> waktu kirim (mencegah kirim ganda). */
const dispatched = new Map<string, number>();

function clearCommandTimer(commandId: string) {
  const timer = commandTimers.get(commandId);
  if (timer) clearTimeout(timer);
  commandTimers.delete(commandId);
}

async function failCommand(commandId: string, reason: string) {
  clearCommandTimer(commandId);
  const { error } = await supabase
    .from('device_commands')
    .update({ status: 'failed', completed_at: nowIso(), error: reason })
    .eq('id', commandId)
    .eq('status', 'sending');
  if (error) logError(`[perintah] gagal menandai ${commandId} gagal:`, error.message);
  else log(`[perintah] ${commandId} gagal: ${reason}`);
}

function dispatchCommand(row: CommandRow) {
  if (row.status !== 'sending' || dispatched.has(row.id)) return;
  dispatched.set(row.id, Date.now());

  const age = Date.now() - Date.parse(row.created_at);
  if (age >= config.commandTimeoutMs) {
    void failCommand(row.id, 'Perintah kedaluwarsa sebelum terkirim ke perangkat');
    return;
  }
  if (!mqttClient.connected) {
    void failCommand(row.id, 'Bridge tidak terhubung ke broker MQTT');
    return;
  }

  const message: SetMessage = { command_id: row.id };
  if (row.target_active !== null) message.active = row.target_active;
  if (row.target_auto_mode !== null) message.auto_mode = row.target_auto_mode;

  mqttClient.publish(topics.deviceSet(row.device_id), JSON.stringify(message), { qos: 1 }, (err) => {
    if (err) void failCommand(row.id, `Gagal publish MQTT: ${err.message}`);
  });
  commandTimers.set(
    row.id,
    setTimeout(() => void failCommand(row.id, 'Perangkat tidak merespons'), config.commandTimeoutMs - age),
  );
  log(`[perintah] -> ${row.device_id} ${JSON.stringify(message)}`);
}

/** Cadangan bila event realtime terlewat: kirim/gagalkan perintah yang masih 'sending'. */
async function sweepPendingCommands() {
  const { data, error } = await supabase
    .from('device_commands')
    .select('id, device_id, target_active, target_auto_mode, status, created_at')
    .eq('status', 'sending')
    .order('created_at');
  if (error) {
    logError('[perintah] gagal membaca antrean:', error.message);
    return;
  }
  for (const row of data as CommandRow[]) dispatchCommand(row);

  const cutoff = Date.now() - config.commandTimeoutMs * 3;
  for (const [id, at] of dispatched) if (at < cutoff) dispatched.delete(id);
}

async function markStaleSubsystemsOffline() {
  const cutoff = new Date(Date.now() - config.offlineAfterSeconds * 1000).toISOString();
  const { data, error } = await supabase
    .from('subsystems')
    .update({ is_online: false })
    .eq('is_online', true)
    .lt('last_seen_at', cutoff)
    .select('type');
  if (error) logError('[status] gagal memeriksa subsistem diam:', error.message);
  else for (const row of data) log(`[status] ${row.type} offline (tidak ada telemetri)`);
}

// ---------------------------------------------------------------------------
// Koneksi
// ---------------------------------------------------------------------------

const mqttClient = mqtt.connect(config.url, {
  username: config.username,
  password: config.password,
  clientId: `smarthouse-bridge-${config.houseId}-${randomUUID().slice(0, 8)}`,
  reconnectPeriod: 3000,
  connectTimeout: 15_000,
});

mqttClient.on('connect', () => {
  log(`[mqtt] terhubung ke ${config.url}`);
  mqttClient.subscribe(topics.bridgeSubscriptions, { qos: 1 }, (err) => {
    if (err) logError('[mqtt] gagal subscribe:', err.message);
    else log(`[mqtt] subscribe ${topics.bridgeSubscriptions.join(', ')}`);
  });
  void sweepPendingCommands();
});
mqttClient.on('reconnect', () => log('[mqtt] mencoba terhubung ulang...'));
mqttClient.on('error', (err) => logError('[mqtt] error:', err.message));

mqttClient.on('message', (topic, payload) => {
  const parsed = parseTopic(config.houseId, topic);
  if (!parsed) return;

  const key = parsed.target === 'subsystem' ? `s:${parsed.subsystem}` : `d:${parsed.device}`;
  void serialize(key, async () => {
    if (parsed.target === 'subsystem' && parsed.kind === 'status') {
      return handleStatus(parsed.subsystem, payload);
    }

    const data = parseJsonObject(payload);
    if (!data) {
      log(`[mqtt] payload bukan objek JSON di ${topic}, diabaikan`);
      return;
    }
    if (parsed.target === 'subsystem') return handleTelemetry(parsed.subsystem, data);
    if (parsed.kind === 'ack') return handleAck(parsed.device, data);
    return handleState(parsed.device, data);
  }).catch((err: unknown) => {
    logError(`[mqtt] gagal memproses ${topic}:`, err instanceof Error ? err.message : err);
  });
});

const channel = supabase
  .channel('bridge-device-commands')
  .on(
    'postgres_changes',
    { event: 'INSERT', schema: 'public', table: 'device_commands', filter: 'status=eq.sending' },
    (payload) => dispatchCommand(payload.new as CommandRow),
  )
  .subscribe((status, err) => {
    log(`[realtime] ${status}${err ? `: ${err.message}` : ''}`);
    if (status === 'SUBSCRIBED') void sweepPendingCommands();
  });

const sweepTimer = setInterval(() => void sweepPendingCommands(), 5_000);
const offlineTimer = setInterval(() => void markStaleSubsystemsOffline(), 15_000);

async function shutdown(signal: string) {
  log(`[bridge] ${signal} diterima, berhenti...`);
  clearInterval(sweepTimer);
  clearInterval(offlineTimer);
  for (const timer of commandTimers.values()) clearTimeout(timer);
  await supabase.removeChannel(channel);
  mqttClient.end(false, {}, () => process.exit(0));
  setTimeout(() => process.exit(0), 3000).unref();
}

process.on('SIGINT', () => void shutdown('SIGINT'));
process.on('SIGTERM', () => void shutdown('SIGTERM'));

log(`[bridge] berjalan untuk rumah "${config.houseId}" (topik ${topics.root}/...)`);

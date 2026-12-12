import 'dotenv/config';

function required(name: string): string {
  const value = process.env[name]?.trim();
  if (!value) {
    throw new Error(`Variabel lingkungan ${name} belum diisi. Salin .env.example menjadi .env.`);
  }
  return value;
}

function numberOr(name: string, fallback: number): number {
  const raw = process.env[name]?.trim();
  if (!raw) return fallback;
  const value = Number(raw);
  if (!Number.isFinite(value) || value <= 0) {
    throw new Error(`Variabel lingkungan ${name} harus angka positif, bukan "${raw}".`);
  }
  return value;
}

export function mqttConfig() {
  return {
    url: required('MQTT_URL'),
    username: process.env.MQTT_USERNAME?.trim() || undefined,
    password: process.env.MQTT_PASSWORD?.trim() || undefined,
    houseId: process.env.HOUSE_ID?.trim() || 'house1',
  };
}

export function bridgeConfig() {
  return {
    ...mqttConfig(),
    supabaseUrl: required('SUPABASE_URL'),
    supabaseServiceRoleKey: required('SUPABASE_SERVICE_ROLE_KEY'),
    /** Batas waktu menunggu ack dari ESP32 sebelum perintah dianggap gagal. */
    commandTimeoutMs: numberOr('COMMAND_TIMEOUT_MS', 10_000),
    /** Subsistem dianggap offline bila tidak ada telemetri selama ini. */
    offlineAfterSeconds: numberOr('OFFLINE_AFTER_SECONDS', 60),
    /** Jarak minimum antar penyimpanan riwayat per subsistem (hemat baris DB). */
    historyIntervalSeconds: numberOr('HISTORY_INTERVAL_SECONDS', 60),
  };
}

export function log(...args: unknown[]) {
  console.log(new Date().toISOString(), ...args);
}

export function logError(...args: unknown[]) {
  console.error(new Date().toISOString(), ...args);
}

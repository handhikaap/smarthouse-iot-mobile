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

const LOCAL_HOSTS = new Set(['localhost', '127.0.0.1', '::1', '[::1]']);

/**
 * Broker di internet wajib TLS (mqtts:// atau wss://) dan username/password.
 * Tanpa itu, siapa pun yang tahu atau menebak topik `smarthouse/{house}/...`
 * dapat memalsukan sensor dan menggerakkan aktuator. Broker lokal
 * (localhost) dikecualikan; ALLOW_INSECURE_MQTT=true hanya untuk demo.
 */
function checkBrokerSecurity(url: string, username?: string, password?: string) {
  if (process.env.ALLOW_INSECURE_MQTT?.trim() === 'true') {
    console.warn('[mqtt] PERINGATAN: ALLOW_INSECURE_MQTT=true, pemeriksaan keamanan broker dilewati.');
    return;
  }
  let parsed: URL;
  try {
    parsed = new URL(url);
  } catch {
    throw new Error(`MQTT_URL bukan URL yang valid: "${url}"`);
  }
  if (LOCAL_HOSTS.has(parsed.hostname)) return;

  if (parsed.protocol !== 'mqtts:' && parsed.protocol !== 'wss:') {
    throw new Error(
      `MQTT_URL "${parsed.protocol}//${parsed.host}" tidak terenkripsi. Broker di internet wajib mqtts:// ` +
        '(mis. HiveMQ Cloud port 8883). Untuk demo saja, setel ALLOW_INSECURE_MQTT=true.',
    );
  }
  if (!username || !password) {
    throw new Error(
      'MQTT_USERNAME dan MQTT_PASSWORD wajib diisi untuk broker di internet, agar hanya perangkat rumah ' +
        'yang bisa publish. Untuk demo saja, setel ALLOW_INSECURE_MQTT=true.',
    );
  }
}

export function mqttConfig() {
  const url = required('MQTT_URL');
  const username = process.env.MQTT_USERNAME?.trim() || undefined;
  const password = process.env.MQTT_PASSWORD?.trim() || undefined;
  checkBrokerSecurity(url, username, password);
  return {
    url,
    username,
    password,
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

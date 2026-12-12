// Kontrak topik MQTT bersama antara ESP32, bridge, dan simulator.
// Detail lengkap: ../../docs/MQTT_TOPICS.md

export const SUBSYSTEMS = ['parking', 'laundry_light', 'safety', 'energy'] as const;
export type Subsystem = (typeof SUBSYSTEMS)[number];

export const DEVICES = ['parking_gate', 'clothesline', 'house_lamp', 'safety_alarm'] as const;
export type DeviceId = (typeof DEVICES)[number];

/** Bridge -> ESP32: perintah ke aktuator. */
export interface SetMessage {
  command_id: string;
  active?: boolean;
  auto_mode?: boolean;
}

/** ESP32 -> bridge: hasil eksekusi perintah. */
export interface AckMessage {
  command_id: string;
  ok: boolean;
  active?: boolean;
  auto_mode?: boolean;
  error?: string;
}

/** ESP32 -> bridge: perubahan status aktuator di luar perintah aplikasi. */
export interface StateMessage {
  active?: boolean;
  auto_mode?: boolean;
  /** 'auto' = dipicu aturan otomatis, dicatat ke Riwayat Controlling. */
  source?: 'auto' | 'manual' | 'boot';
}

export function topicsFor(houseId: string) {
  const root = `smarthouse/${houseId}`;
  return {
    root,
    telemetry: (s: Subsystem) => `${root}/${s}/telemetry`,
    status: (s: Subsystem) => `${root}/${s}/status`,
    deviceSet: (d: DeviceId) => `${root}/device/${d}/set`,
    deviceAck: (d: DeviceId) => `${root}/device/${d}/ack`,
    deviceState: (d: DeviceId) => `${root}/device/${d}/state`,
    /** Pola langganan untuk bridge. */
    bridgeSubscriptions: [
      `${root}/+/telemetry`,
      `${root}/+/status`,
      `${root}/device/+/ack`,
      `${root}/device/+/state`,
    ],
  };
}

export type ParsedTopic =
  | { target: 'subsystem'; kind: 'telemetry' | 'status'; subsystem: Subsystem }
  | { target: 'device'; kind: 'ack' | 'state'; device: DeviceId };

/**
 * smarthouse/<house>/<subsystem>/(telemetry|status)
 * smarthouse/<house>/device/<device>/(ack|state)
 */
export function parseTopic(houseId: string, topic: string): ParsedTopic | null {
  const parts = topic.split('/');
  if (parts[0] !== 'smarthouse' || parts[1] !== houseId) return null;

  if (parts.length === 4) {
    const [, , subsystem, kind] = parts;
    if (!(SUBSYSTEMS as readonly string[]).includes(subsystem)) return null;
    if (kind === 'telemetry' || kind === 'status') {
      return { target: 'subsystem', kind, subsystem: subsystem as Subsystem };
    }
  }

  if (parts.length === 5 && parts[2] === 'device') {
    const [, , , device, kind] = parts;
    if (!(DEVICES as readonly string[]).includes(device)) return null;
    if (kind === 'ack' || kind === 'state') {
      return { target: 'device', kind, device: device as DeviceId };
    }
  }

  return null;
}

export function parseJsonObject(payload: Buffer): Record<string, unknown> | null {
  try {
    const value: unknown = JSON.parse(payload.toString('utf8'));
    return value !== null && typeof value === 'object' && !Array.isArray(value)
      ? (value as Record<string, unknown>)
      : null;
  } catch {
    return null;
  }
}

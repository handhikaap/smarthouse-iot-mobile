// Simulator ESP32: meniru 4 subsistem Smart House 1 lewat MQTT, lengkap dengan
// Last Will, telemetri berkala, ack perintah, dan aturan otomatis sederhana.
//
//   npm run simulate                       # semua subsistem
//   SIM_ONLY=safety,energy npm run simulate  # sebagian saja (uji status offline)
//   SIM_FAIL_RATE=0.3 npm run simulate     # 30% perintah ditolak (uji status Gagal)

import mqtt, { type MqttClient } from 'mqtt';

import { log, mqttConfig } from './config.js';
import {
  SUBSYSTEMS,
  parseJsonObject,
  topicsFor,
  type AckMessage,
  type DeviceId,
  type StateMessage,
  type Subsystem,
} from './topics.js';

const config = mqttConfig();
const topics = topicsFor(config.houseId);
const intervalMs = Number(process.env.SIM_INTERVAL_MS ?? 5000);
const failRate = Number(process.env.SIM_FAIL_RATE ?? 0);
const only = (process.env.SIM_ONLY ?? '')
  .split(',')
  .map((s) => s.trim())
  .filter(Boolean);

interface DeviceState {
  active: boolean;
  autoMode: boolean;
}

// Nilai awal sama dengan data awal di migrasi Supabase.
const devices: Record<DeviceId, DeviceState> = {
  parking_gate: { active: false, autoMode: true },
  clothesline: { active: true, autoMode: true },
  house_lamp: { active: true, autoMode: false },
  safety_alarm: { active: false, autoMode: true },
};

const DEVICES_OF: Record<Subsystem, DeviceId[]> = {
  parking: ['parking_gate'],
  laundry_light: ['clothesline', 'house_lamp'],
  safety: ['safety_alarm'],
  energy: [],
};

const sensors = {
  slotsUsed: 1,
  rainRaw: 300,
  rainTicks: 0,
  gas: 175,
  gasLeakTicks: 0,
  flame: false,
  battery: 85,
  solarVoltage: 12.6,
};

function walk(value: number, step: number, min: number, max: number) {
  const next = value + (Math.random() * 2 - 1) * step;
  return Math.min(max, Math.max(min, next));
}

function round(value: number, digits = 1) {
  const f = 10 ** digits;
  return Math.round(value * f) / f;
}

function publishState(client: MqttClient, device: DeviceId, source: StateMessage['source']) {
  const state = devices[device];
  const message: StateMessage = { active: state.active, auto_mode: state.autoMode, source };
  client.publish(topics.deviceState(device), JSON.stringify(message), { qos: 1 });
}

/** Aturan otomatis: hanya berlaku bila perangkat dalam mode otomatis. */
function setAuto(client: MqttClient, device: DeviceId, active: boolean) {
  const state = devices[device];
  if (!state.autoMode || state.active === active) return;
  state.active = active;
  log(`[sim] otomatis: ${device} -> ${active ? 'aktif' : 'nonaktif'}`);
  publishState(client, device, 'auto');
}

function nextTelemetry(client: MqttClient, subsystem: Subsystem): Record<string, unknown> {
  switch (subsystem) {
    case 'parking': {
      if (Math.random() < 0.1) {
        const arriving = Math.random() < 0.5 && sensors.slotsUsed < 2;
        sensors.slotsUsed = arriving ? sensors.slotsUsed + 1 : Math.max(0, sensors.slotsUsed - 1);
        if (arriving) setAuto(client, 'parking_gate', true);
      } else {
        setAuto(client, 'parking_gate', false);
      }
      return { slots_used: sensors.slotsUsed, slots_total: 2 };
    }
    case 'laundry_light': {
      // Sesekali hujan yang bertahan beberapa pembacaan; batas basah sama dengan firmware.
      if (sensors.rainTicks === 0 && Math.random() < 0.03) sensors.rainTicks = 12;
      if (sensors.rainTicks > 0) {
        sensors.rainTicks--;
        sensors.rainRaw = 2400 + Math.random() * 600;
      } else {
        sensors.rainRaw = walk(Math.min(sensors.rainRaw, 500), 30, 150, 500);
      }
      const wet = sensors.rainRaw > 1800;
      setAuto(client, 'clothesline', !wet);
      const hour = new Date().getHours();
      setAuto(client, 'house_lamp', hour >= 18 || hour < 6);
      return { rain_raw: Math.round(sensors.rainRaw), wet };
    }
    case 'safety': {
      // Sesekali ada kebocoran gas yang bertahan beberapa pembacaan.
      if (sensors.gasLeakTicks === 0 && Math.random() < 0.02) sensors.gasLeakTicks = 6;
      if (sensors.gasLeakTicks > 0) {
        sensors.gasLeakTicks--;
        sensors.gas = 240 + Math.random() * 20;
      } else {
        sensors.gas = walk(Math.min(sensors.gas, 210), 8, 140, 220);
      }
      sensors.flame = Math.random() < 0.003;
      setAuto(client, 'safety_alarm', sensors.gas > 230 || sensors.flame);
      return { gas_ppm: Math.round(sensors.gas), flame: sensors.flame };
    }
    case 'energy': {
      sensors.solarVoltage = walk(sensors.solarVoltage, 0.2, 11, 14.5);
      const charging = sensors.solarVoltage > 12;
      sensors.battery = walk(sensors.battery + (charging ? 0.3 : -0.3), 0.5, 50, 100);
      return {
        battery_pct: Math.round(sensors.battery),
        solar_voltage: round(sensors.solarVoltage),
        charging,
      };
    }
  }
}

function startSubsystem(subsystem: Subsystem) {
  const statusTopic = topics.status(subsystem);
  const client = mqtt.connect(config.url, {
    // Broker dengan ACL menolak simulator yang memakai kredensial bridge.
    username: process.env.SIM_MQTT_USERNAME?.trim() || config.username,
    password: process.env.SIM_MQTT_PASSWORD?.trim() || config.password,
    clientId: `smarthouse-sim-${config.houseId}-${subsystem}-${Math.random().toString(16).slice(2, 8)}`,
    reconnectPeriod: 3000,
    will: { topic: statusTopic, payload: Buffer.from('offline'), qos: 1, retain: true },
  });

  client.on('connect', () => {
    log(`[sim] ${subsystem} terhubung`);
    client.publish(statusTopic, 'online', { qos: 1, retain: true });
    for (const device of DEVICES_OF[subsystem]) {
      client.subscribe(topics.deviceSet(device), { qos: 1 });
      publishState(client, device, 'boot');
    }
  });
  client.on('error', (err) => log(`[sim] ${subsystem} error: ${err.message}`));

  client.on('message', (topic, payload) => {
    const device = DEVICES_OF[subsystem].find((d) => topics.deviceSet(d) === topic);
    const data = parseJsonObject(payload);
    if (!device || !data || typeof data.command_id !== 'string') return;

    const state = devices[device];
    setTimeout(() => {
      const ok = Math.random() >= failRate;
      if (ok) {
        if (typeof data.active === 'boolean') state.active = data.active;
        if (typeof data.auto_mode === 'boolean') state.autoMode = data.auto_mode;
      }
      const ack: AckMessage = {
        command_id: data.command_id as string,
        ok,
        active: state.active,
        auto_mode: state.autoMode,
        ...(ok ? {} : { error: 'Simulasi: aktuator macet' }),
      };
      client.publish(topics.deviceAck(device), JSON.stringify(ack), { qos: 1 });
      log(`[sim] perintah ${device} ${JSON.stringify(data)} -> ${ok ? 'OK' : 'GAGAL'}`);
    }, 400 + Math.random() * 600); // jeda seperti servo bergerak
  });

  setInterval(() => {
    if (!client.connected) return;
    const telemetry = nextTelemetry(client, subsystem);
    // Ditandai agar riwayatnya tersimpan sebagai source = 'simulator', bukan data sensor.
    client.publish(topics.telemetry(subsystem), JSON.stringify({ ...telemetry, simulated: true }), {
      qos: 0,
    });
  }, intervalMs);
}

const selected = SUBSYSTEMS.filter((s) => only.length === 0 || only.includes(s));
log(`[sim] mensimulasikan ${selected.join(', ')} untuk rumah "${config.houseId}" tiap ${intervalMs} ms`);
selected.forEach(startSubsystem);

// Ctrl+C: keluar tanpa DISCONNECT agar broker mengirim Last Will (status offline).
process.on('SIGINT', () => process.exit(0));

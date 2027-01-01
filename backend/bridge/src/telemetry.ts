// Validasi telemetri dan ringkasan riwayat per jendela simpan (tanpa I/O, mudah diuji).

import type { Subsystem } from './topics.js';

type Rule = { min: number; max: number; integer?: boolean } | 'boolean';

/** Kunci telemetri yang diterima per subsistem dan rentang fisik yang masuk akal. */
export const TELEMETRY_SCHEMA: Record<Subsystem, Record<string, Rule>> = {
  parking: {
    slots_used: { min: 0, max: 100, integer: true },
    slots_total: { min: 1, max: 100, integer: true },
  },
  laundry_light: {
    rain_raw: { min: 0, max: 4095, integer: true }, // ADC 12-bit ESP32, tinggi = basah
    wet: 'boolean',
    temperature: { min: -20, max: 80 },
    humidity: { min: 0, max: 100 },
  },
  safety: {
    gas_ppm: { min: 0, max: 50_000 },
    flame: 'boolean',
  },
  energy: {
    battery_pct: { min: 0, max: 100 },
    solar_voltage: { min: 0, max: 60 },
    charging: 'boolean',
  },
};

/** Kunci telemetri yang disimpan ke riwayat grafik: nama parameter & satuan. */
export const HISTORY_SERIES: Record<Subsystem, Record<string, [name: string, unit: string]>> = {
  parking: { slots_used: ['Slot Terisi', 'mobil'] },
  laundry_light: {
    rain_raw: ['Nilai Sensor Hujan', ''],
    temperature: ['Suhu Udara', '°C'],
    humidity: ['Kelembapan Udara', '%'],
  },
  safety: { gas_ppm: ['Kadar Gas', 'ppm'] },
  energy: {
    battery_pct: ['Kapasitas Baterai', '%'],
    solar_voltage: ['Tegangan Panel Surya', 'V'],
  },
};

export type TelemetryValues = Record<string, number | boolean>;

/**
 * Menyaring payload ke kunci yang dikenal dengan tipe & rentang benar.
 * Kunci lain diabaikan; kunci dikenal yang nilainya salah masuk `rejected`.
 */
export function cleanTelemetry(subsystem: Subsystem, data: Record<string, unknown>) {
  const values: TelemetryValues = {};
  const rejected: string[] = [];
  for (const [key, rule] of Object.entries(TELEMETRY_SCHEMA[subsystem])) {
    if (!(key in data)) continue;
    const v = data[key];
    const ok =
      rule === 'boolean'
        ? typeof v === 'boolean'
        : typeof v === 'number' &&
          Number.isFinite(v) &&
          v >= rule.min &&
          v <= rule.max &&
          (!rule.integer || Number.isInteger(v));
    if (ok) values[key] = v as number | boolean;
    else rejected.push(key);
  }
  if (
    typeof values.slots_used === 'number' &&
    typeof values.slots_total === 'number' &&
    values.slots_used > values.slots_total
  ) {
    delete values.slots_used;
    rejected.push('slots_used');
  }
  return { values, rejected };
}

/**
 * Menggabungkan telemetri ke `readings` sesuai kontrak (kunci yang tidak
 * dikirim memakai nilai terakhir), dengan tiga batas:
 *  - kunci yang dikirim dengan nilai salah dihapus (tampil '-'), bukan
 *    menyisakan nilai lama seolah-olah terkini;
 *  - kunci yang tidak diperbarui lebih dari `maxAgeMs` dihapus (sensor mati);
 *  - slots_used > slots_total dibuang walau keduanya dari payload berbeda.
 * `seen` = waktu terakhir tiap kunci diterima; diperbarui di tempat.
 */
export function mergeReadings(
  previous: Record<string, unknown>,
  values: TelemetryValues,
  rejected: string[],
  seen: Map<string, number>,
  now: number,
  maxAgeMs: number,
) {
  for (const key of Object.keys(values)) seen.set(key, now);
  const readings: Record<string, unknown> = { ...previous, ...values };
  const dropped: string[] = [];
  const drop = (key: string) => {
    delete readings[key];
    seen.delete(key);
  };
  for (const key of rejected) drop(key);
  for (const key of Object.keys(readings)) {
    const at = seen.get(key);
    // Kunci dari sebelum bridge berjalan: diberi satu masa tenggang.
    if (at === undefined) seen.set(key, now);
    else if (now - at > maxAgeMs) drop(key);
  }
  if (
    typeof readings.slots_used === 'number' &&
    typeof readings.slots_total === 'number' &&
    readings.slots_used > readings.slots_total
  ) {
    drop('slots_used');
    dropped.push('slots_used');
  }
  return { readings, dropped };
}

/** Telemetri yang terkumpul sejak penyimpanan riwayat terakhir satu subsistem. */
export interface HistoryWindow {
  startedAt: number;
  /** Waktu telemetri terakhir di jendela = waktu baris riwayat. */
  lastAt: number;
  simulated: boolean;
  series: Map<string, { last: number; min: number; max: number }>;
}

/** Menambah satu telemetri ke jendela; jendela baru dibuat bila belum ada. */
export function addToWindow(
  window: HistoryWindow | undefined,
  subsystem: Subsystem,
  values: TelemetryValues,
  now: number,
  simulated: boolean,
): HistoryWindow {
  const w = window ?? { startedAt: now, lastAt: now, simulated, series: new Map() };
  w.lastAt = now;
  w.simulated ||= simulated;
  for (const key of Object.keys(HISTORY_SERIES[subsystem])) {
    const v = values[key];
    if (typeof v !== 'number') continue;
    const s = w.series.get(key);
    if (s) {
      s.last = v;
      s.min = Math.min(s.min, v);
      s.max = Math.max(s.max, v);
    } else {
      w.series.set(key, { last: v, min: v, max: v });
    }
  }
  return w;
}

/** Jendela sudah selebar interval simpan dan siap ditulis ke riwayat. */
export function isWindowDue(w: HistoryWindow, now: number, intervalMs: number) {
  return now - w.startedAt >= intervalMs;
}

/**
 * Baris sensor_readings dari satu jendela: `value` = pembacaan terakhir (nilai
 * sensor sebenarnya, mis. jumlah mobil tetap bulat), min/max = ekstrem jendela
 * agar lonjakan singkat (gas bocor 30 detik) tetap terekam. Waktunya = telemetri
 * terakhir di jendela, bukan waktu tulis (ESP32 bisa putus di tengah jendela).
 */
export function windowRows(subsystem: Subsystem, w: HistoryWindow, windowSeconds: number) {
  return [...w.series].map(([key, s]) => {
    const [parameterName, unit] = HISTORY_SERIES[subsystem][key];
    return {
      subsystem,
      parameter_key: key,
      parameter_name: parameterName,
      unit,
      value: s.last,
      min_value: s.min,
      max_value: s.max,
      source: w.simulated ? 'simulator' : 'sensor',
      recorded_at: new Date(w.lastAt).toISOString(),
      window_seconds: windowSeconds,
    };
  });
}

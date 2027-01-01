import assert from 'node:assert/strict';
import { test } from 'node:test';

import { addToWindow, cleanTelemetry, isWindowDue, mergeReadings, windowRows } from './telemetry.js';

test('cleanTelemetry membuang nilai salah tipe, di luar rentang, dan kunci asing', () => {
  const { values, rejected } = cleanTelemetry('energy', {
    battery_pct: -5,
    solar_voltage: 12.6,
    charging: 'yes',
    simulated: true,
  });
  assert.deepEqual(values, { solar_voltage: 12.6 });
  assert.deepEqual(rejected.sort(), ['battery_pct', 'charging']);
});

test('cleanTelemetry menolak slot pecahan dan slot terisi melebihi kapasitas', () => {
  assert.deepEqual(cleanTelemetry('parking', { slots_used: 1.5 }).values, {});
  const { values, rejected } = cleanTelemetry('parking', { slots_used: 3, slots_total: 2 });
  assert.deepEqual(values, { slots_total: 2 });
  assert.deepEqual(rejected, ['slots_used']);
});

test('sensor hujan: hanya bilangan ADC 0-4095 dan wet boolean yang diterima', () => {
  assert.deepEqual(cleanTelemetry('laundry_light', { rain_raw: 2600, wet: true }), {
    values: { rain_raw: 2600, wet: true },
    rejected: [],
  });
  const { values, rejected } = cleanTelemetry('laundry_light', { rain_raw: 4096, wet: 'true' });
  assert.deepEqual(values, {});
  assert.deepEqual(rejected, ['rain_raw', 'wet']);

  // `wet` tidak punya grafik; hanya nilai mentahnya yang masuk riwayat.
  const w = addToWindow(undefined, 'laundry_light', { rain_raw: 2600, wet: true }, 0, false);
  assert.deepEqual(
    windowRows('laundry_light', w, 60).map((r) => [r.parameter_key, r.parameter_name, r.unit, r.value]),
    [['rain_raw', 'Nilai Sensor Hujan', '', 2600]],
  );
});

test('jendela riwayat menyimpan nilai terakhir dan menangkap lonjakan singkat', () => {
  let w = addToWindow(undefined, 'safety', { gas_ppm: 180, flame: false }, 0, false);
  w = addToWindow(w, 'safety', { gas_ppm: 250 }, 5_000, false);
  w = addToWindow(w, 'safety', { gas_ppm: 190 }, 10_000, true);
  assert.equal(w.startedAt, 0);
  assert.deepEqual(windowRows('safety', w, 60), [
    {
      subsystem: 'safety',
      parameter_key: 'gas_ppm',
      parameter_name: 'Kadar Gas',
      unit: 'ppm',
      value: 190,
      min_value: 180,
      max_value: 250,
      source: 'simulator',
      recorded_at: new Date(10_000).toISOString(),
      window_seconds: 60,
    },
  ]);
});

test('lonjakan sebelum ESP32 putus tercatat pada waktunya, bukan saat sambung lagi', () => {
  const w = addToWindow(undefined, 'safety', { gas_ppm: 250 }, 1_000, false);
  // Timer flush berjalan 60 detik kemudian walau tidak ada telemetri baru.
  assert.equal(isWindowDue(w, 61_000, 60_000), true);
  const [row] = windowRows('safety', w, 60);
  assert.equal(row.max_value, 250);
  assert.equal(row.recorded_at, new Date(1_000).toISOString());
});

test('mergeReadings menghapus nilai ditolak, nilai basi, dan slot melebihi kapasitas', () => {
  const seen = new Map<string, number>();
  // Bridge baru mulai: nilai lama di database diberi masa tenggang.
  let r = mergeReadings({ humidity: 68, temperature: 28 }, { temperature: 29 }, [], seen, 0, 60_000);
  assert.deepEqual(r.readings, { humidity: 68, temperature: 29 });
  // Kelembapan dikirim salah (150): dihapus, bukan menyisakan 68 seolah terkini.
  r = mergeReadings(r.readings, { temperature: 29.5 }, ['humidity'], seen, 5_000, 60_000);
  assert.deepEqual(r.readings, { temperature: 29.5 });

  // Kunci tidak terkirim > 60 detik dianggap sensor mati.
  const s2 = new Map<string, number>();
  r = mergeReadings({}, { gas_ppm: 180, flame: false }, [], s2, 0, 60_000);
  r = mergeReadings(r.readings, { gas_ppm: 185 }, [], s2, 30_000, 60_000);
  assert.deepEqual(r.readings, { gas_ppm: 185, flame: false });
  r = mergeReadings(r.readings, { gas_ppm: 190 }, [], s2, 61_000, 60_000);
  assert.deepEqual(r.readings, { gas_ppm: 190 });

  // Kapasitas dari payload sebelumnya.
  const s3 = new Map<string, number>();
  r = mergeReadings({}, { slots_total: 2 }, [], s3, 0, 60_000);
  r = mergeReadings(r.readings, { slots_used: 5 }, [], s3, 1_000, 60_000);
  assert.deepEqual(r.readings, { slots_total: 2 });
  assert.deepEqual(r.dropped, ['slots_used']);
});

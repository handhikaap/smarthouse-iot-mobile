import assert from 'node:assert/strict';
import { test } from 'node:test';

import { addToWindow, cleanTelemetry, windowRows } from './telemetry.js';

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

test('jendela riwayat menyimpan nilai terakhir dan menangkap lonjakan singkat', () => {
  let w = addToWindow(undefined, 'safety', { gas_ppm: 180, flame: false }, 0, false);
  w = addToWindow(w, 'safety', { gas_ppm: 250 }, 5_000, false);
  w = addToWindow(w, 'safety', { gas_ppm: 190 }, 10_000, true);
  assert.equal(w.startedAt, 0);
  assert.deepEqual(windowRows('safety', w), [
    {
      subsystem: 'safety',
      parameter_name: 'Kadar Gas',
      unit: 'ppm',
      value: 190,
      min_value: 180,
      max_value: 250,
      source: 'simulator',
    },
  ]);
});

-- OPSIONAL: isi 30 hari data sensor demo agar grafik historis tidak kosong saat
-- demo sebelum hardware lama berjalan. Butuh migrasi s.d. 20261217000000_audit_followups.sql.
--
-- * Tiap menit, sama dengan bridge (±260 ribu baris, beberapa detik).
-- * Ditandai source = 'seed'; aplikasi menyebut jumlah data demo di Detail.
-- * Aman dijalankan ulang: seed lama diganti, bukan digandakan.
-- * Hanya mengisi waktu SEBELUM data sensor/simulator pertama tiap subsistem,
--   jadi tidak pernah tumpang tindih dengan data asli.
--
-- Hapus lagi (data sensor asli & simulator TIDAK ikut terhapus):
--   delete from public.sensor_readings where source = 'seed';

delete from public.sensor_readings where source = 'seed';

with real_start as (
  select subsystem, min(recorded_at) as first_at
  from public.sensor_readings
  group by subsystem
)
insert into public.sensor_readings
  (subsystem, parameter_key, parameter_name, unit, value, recorded_at, source, window_seconds)
select p.subsystem,
       p.parameter_key,
       p.parameter_name,
       p.unit,
       round(case p.parameter_key
         -- Jumlah mobil selalu bulat 0–2, berganti paling cepat tiap 90 menit.
         when 'slots_used' then abs(hashtext((extract(epoch from t.ts)::bigint / 5400)::text)::bigint) % 3
         -- Hujan ±40 menit tiap ±9 jam; selebihnya kering.
         when 'rain_raw' then round((case when extract(epoch from t.ts)::bigint % 32400 < 2400 then 2600 else 300 end
           + (random() - 0.5) * 120)::numeric)
         when 'temperature' then 29 + 3.5 * d.day + (random() - 0.5) * 0.6
         when 'humidity' then 68 - 12 * d.day + (random() - 0.5) * 4
         -- Gas berubah perlahan (dua gelombang ±5 jam & ±1,3 jam), bukan acak per baris.
         when 'gas_ppm' then 175
           + 12 * sin(2 * pi() * extract(epoch from t.ts) / 19000)
           + 6 * sin(2 * pi() * extract(epoch from t.ts) / 4700)
           + (random() - 0.5) * 4
         when 'battery_pct' then 80 + 15 * d.day + (random() - 0.5) * 2
         when 'solar_voltage' then greatest(11.4, 12.4 + 1.6 * d.day + (random() - 0.5) * 0.2)
       end::numeric, 1)::double precision,
       t.ts,
       'seed',
       60
from (
  values
    ('parking',       'slots_used',    'Slot Terisi',          'mobil'),
    ('laundry_light', 'rain_raw',      'Nilai Sensor Hujan',   ''),
    ('laundry_light', 'temperature',   'Suhu Udara',           '°C'),
    ('laundry_light', 'humidity',      'Kelembapan Udara',     '%'),
    ('safety',        'gas_ppm',       'Kadar Gas',            'ppm'),
    ('energy',        'battery_pct',   'Kapasitas Baterai',    '%'),
    ('energy',        'solar_voltage', 'Tegangan Panel Surya', 'V')
) as p (subsystem, parameter_key, parameter_name, unit)
cross join generate_series(now() - interval '30 days', now() - interval '1 minute', interval '1 minute') as t (ts)
left join real_start rs on rs.subsystem = p.subsystem
-- Pola harian: +1 sekitar pukul 15.00 WIB (terik), -1 sekitar 03.00 WIB.
cross join lateral (
  select sin(2 * pi() * (
           extract(hour from t.ts at time zone 'Asia/Jakarta')
           + extract(minute from t.ts at time zone 'Asia/Jakarta') / 60 - 9
         ) / 24) as day
) as d
where t.ts < coalesce(rs.first_at, now());

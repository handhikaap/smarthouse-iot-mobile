-- OPSIONAL: isi 30 hari data sensor demo agar grafik historis tidak kosong saat
-- demo sebelum hardware lama berjalan. Butuh migrasi 20261215000000_data_quality.sql.
--
-- * Tiap menit, sama dengan bridge, agar rata-rata periode tidak berat sebelah
--   saat bercampur dengan data asli (±260 ribu baris, beberapa detik).
-- * Ditandai source = 'seed'. Jalankan sebelum hardware mengirim data; bila
--   tumpang tindih, statistik periode mencampur seed dan data asli.
--
-- Hapus lagi (data sensor asli & simulator TIDAK ikut terhapus):
--   delete from public.sensor_readings where source = 'seed';

insert into public.sensor_readings (subsystem, parameter_name, unit, value, recorded_at, source)
select p.subsystem,
       p.parameter_name,
       p.unit,
       round(case p.parameter_name
         -- Jumlah mobil selalu bulat 0–2, berganti paling cepat tiap 90 menit.
         when 'Slot Terisi' then abs(hashtext((extract(epoch from t.ts)::bigint / 5400)::text)::bigint) % 3
         when 'Suhu Udara' then 29 + 3.5 * d.day + (random() - 0.5) * 0.6
         when 'Kelembapan Udara' then 68 - 12 * d.day + (random() - 0.5) * 4
         when 'Kadar Gas' then 175 + (random() - 0.5) * 30
         when 'Kapasitas Baterai' then 80 + 15 * d.day + (random() - 0.5) * 2
         when 'Tegangan Panel Surya' then greatest(11.4, 12.4 + 1.6 * d.day + (random() - 0.5) * 0.2)
       end::numeric, 1)::double precision,
       t.ts,
       'seed'
from (
  values
    ('parking',       'Slot Terisi',          'mobil'),
    ('laundry_light', 'Suhu Udara',           '°C'),
    ('laundry_light', 'Kelembapan Udara',     '%'),
    ('safety',        'Kadar Gas',            'ppm'),
    ('energy',        'Kapasitas Baterai',    '%'),
    ('energy',        'Tegangan Panel Surya', 'V')
) as p (subsystem, parameter_name, unit)
cross join generate_series(now() - interval '30 days', now() - interval '1 minute', interval '1 minute') as t (ts)
-- Pola harian: +1 sekitar pukul 15.00 WIB (terik), -1 sekitar 03.00 WIB.
cross join lateral (
  select sin(2 * pi() * (
           extract(hour from t.ts at time zone 'Asia/Jakarta')
           + extract(minute from t.ts at time zone 'Asia/Jakarta') / 60 - 9
         ) / 24) as day
) as d;

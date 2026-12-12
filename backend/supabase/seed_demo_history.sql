-- OPSIONAL: isi 30 hari data sensor palsu (tiap 30 menit) agar grafik historis
-- tidak kosong saat demo sebelum hardware lama berjalan.
-- Hapus lagi dengan:  delete from public.sensor_readings where recorded_at < now() - interval '1 hour';

insert into public.sensor_readings (subsystem, parameter_name, unit, value, recorded_at)
select s.subsystem,
       s.parameter_name,
       s.unit,
       round((s.min_val + random() * (s.max_val - s.min_val))::numeric, 1)::double precision,
       t.ts
from (
  values
    ('parking',       'Slot Terisi',          'mobil', 0.0,   2.0),
    ('laundry_light', 'Suhu Udara',           '°C',    25.5,  32.5),
    ('laundry_light', 'Kelembapan Udara',     '%',     55.0,  82.0),
    ('safety',        'Kadar Gas',            'ppm',   145.0, 225.0),
    ('energy',        'Kapasitas Baterai',    '%',     58.0,  98.0),
    ('energy',        'Tegangan Panel Surya', 'V',     11.4,  14.1)
) as s (subsystem, parameter_name, unit, min_val, max_val)
cross join generate_series(now() - interval '30 days', now() - interval '30 minutes', interval '30 minutes') as t (ts);

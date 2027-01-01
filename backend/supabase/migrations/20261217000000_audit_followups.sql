-- Smart House 1 — tindak lanjut audit data.
-- Jalankan sekali di Supabase SQL Editor, SETELAH 20261216000000_alerts_and_chart.sql.
--
--  * sensor_readings.parameter_key: kunci telemetri (gas_ppm, ...) dari bridge.
--    Ambang bahaya dicocokkan lewat kunci kontrak ini, bukan nama tampilan.
--  * sensor_readings.window_seconds: lama waktu yang diwakili satu baris.
--    Rata-rata grafik & statistik berbobot waktu, jadi tetap benar bila
--    HISTORY_INTERVAL_SECONDS diubah atau data berbeda interval bercampur.
--  * Baris seed lama (sebelum kolom source ada) ditandai source = 'seed'.
--  * get_history_stats: jumlah baris non-sensor (simulator/seed) per parameter.
--  * Kartu Parkiran: tidak lagi menebak kapasitas 2 bila ESP32 tidak mengirimnya.

alter table public.sensor_readings
  add column parameter_key text,
  add column window_seconds integer check (window_seconds > 0);

-- Baris lama: nama parameter -> kunci, sesuai HISTORY_SERIES di bridge.
update public.sensor_readings
set parameter_key = case parameter_name
  when 'Slot Terisi'          then 'slots_used'
  when 'Suhu Udara'           then 'temperature'
  when 'Kelembapan Udara'     then 'humidity'
  when 'Kadar Gas'            then 'gas_ppm'
  when 'Kapasitas Baterai'    then 'battery_pct'
  when 'Tegangan Panel Surya' then 'solar_voltage'
end
where parameter_key is null;

-- Seed lama dibuat satu generate_series tiap 30 menit: semua barisnya punya
-- sisa waktu (mod 30 menit) yang sama sampai mikrodetik. Data bridge tidak
-- mungkin berbagi sisa yang sama pada >= 1000 baris. Baris ini mewakili 30 menit.
with seed_phase as (
  select mod(extract(epoch from recorded_at), 1800) as phase
  from public.sensor_readings
  where source = 'sensor' and min_value is null
  group by 1
  having count(*) >= 1000
)
update public.sensor_readings r
set source = 'seed', window_seconds = 1800
from seed_phase s
where r.source = 'sensor'
  and r.min_value is null
  and mod(extract(epoch from r.recorded_at), 1800) = s.phase;

-- ---------------------------------------------------------------------------
-- RPC riwayat: rata-rata berbobot waktu (baris lama tanpa window_seconds = 60 detik)
-- ---------------------------------------------------------------------------

create or replace function public.get_history(
  p_subsystem text,
  p_days integer,
  p_buckets integer default 60,
  p_utc_offset_minutes integer default 0
)
returns table (
  parameter_name text,
  unit           text,
  bucket         timestamptz,
  value          double precision,
  min_value      double precision,
  max_value      double precision
)
language sql
stable
security invoker
set search_path = ''
as $$
  with params as (
    select least(greatest(p_days, 1), 30) as days,
           least(greatest(p_buckets, 6), 200) as buckets
  )
  select r.parameter_name,
         r.unit,
         to_timestamp(avg(extract(epoch from r.recorded_at))::double precision) as bucket,
         round((sum(r.value * coalesce(r.window_seconds, 60))
                / sum(coalesce(r.window_seconds, 60)))::numeric, 1)::double precision as value,
         round(min(coalesce(r.min_value, r.value))::numeric, 1)::double precision as min_value,
         round(max(coalesce(r.max_value, r.value))::numeric, 1)::double precision as max_value
  from public.sensor_readings r
  cross join params p
  where r.subsystem = p_subsystem
    and r.recorded_at >= now() - make_interval(days => p.days)
  group by r.parameter_name,
           r.unit,
           date_bin(
             make_interval(secs => greatest(60, p.days * 86400 / p.buckets)),
             r.recorded_at,
             timestamptz '2000-01-01 00:00+00' - make_interval(mins => p_utc_offset_minutes)
           )
  order by 1, 3;
$$;

drop function public.get_history_stats(text, integer);

create function public.get_history_stats(p_subsystem text, p_days integer)
returns table (
  parameter_name  text,
  sample_count    bigint,
  avg_value       double precision,
  min_value       double precision,
  max_value       double precision,
  last_at         timestamptz,
  alert_above     double precision,
  simulated_count bigint
)
language sql
stable
security invoker
set search_path = ''
as $$
  select r.parameter_name,
         count(*),
         round((sum(r.value * coalesce(r.window_seconds, 60))
                / sum(coalesce(r.window_seconds, 60)))::numeric, 1)::double precision,
         min(coalesce(r.min_value, r.value)),
         max(coalesce(r.max_value, r.value)),
         max(r.recorded_at),
         case when bool_or(r.parameter_key = 'gas_ppm')
              then public.gas_alert_ppm()::double precision end,
         count(*) filter (where r.source <> 'sensor')
  from public.sensor_readings r
  where r.subsystem = p_subsystem
    and r.recorded_at >= now() - make_interval(days => least(greatest(p_days, 1), 30))
  group by r.parameter_name;
$$;

revoke execute on function public.get_history_stats(text, integer) from public, anon;
grant execute on function public.get_history_stats(text, integer) to authenticated;

-- ---------------------------------------------------------------------------
-- Kartu dashboard: sama dengan 20261216, kecuali kapasitas parkir
-- ---------------------------------------------------------------------------

create or replace function public.compose_subsystem()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  r       jsonb := new.readings;
  gas     numeric := (r ->> 'gas_ppm')::numeric;
  flame   boolean := coalesce((r ->> 'flame')::boolean, false);
  battery numeric := (r ->> 'battery_pct')::numeric;
begin
  new.metrics := case new.type
    when 'parking' then jsonb_build_array(
      public.metric(
        'Slot',
        -- Tanpa kapasitas dari ESP32, tampilkan jumlah terisi saja (tidak menebak 2).
        case when r ? 'slots_total'
             then coalesce(r ->> 'slots_used', '-') || '/' || (r ->> 'slots_total')
             else coalesce(r ->> 'slots_used', '-')
        end,
        'terisi'
      ),
      public.metric('Palang', public.device_state_label('parking_gate'))
    )
    when 'laundry_light' then jsonb_build_array(
      public.metric('Suhu', round((r ->> 'temperature')::numeric, 1)::text, '°C'),
      public.metric('Kelembapan', round((r ->> 'humidity')::numeric)::text, '%'),
      public.metric('Jemuran', public.device_state_label('clothesline')),
      public.metric('Lampu', public.device_state_label('house_lamp'))
    )
    when 'safety' then jsonb_build_array(
      public.metric('Gas', round(gas)::text, 'ppm'),
      public.metric('Api', case when flame then 'Terdeteksi' else 'Tidak ada' end),
      public.metric('Alarm', public.device_state_label('safety_alarm'))
    )
    when 'energy' then jsonb_build_array(
      public.metric('Baterai', round(battery)::text, '%'),
      public.metric('Tegangan panel', round((r ->> 'solar_voltage')::numeric, 1)::text, 'V'),
      public.metric(
        'Panel surya',
        case
          when (r ->> 'charging') is null then '-'
          when (r ->> 'charging')::boolean then 'Mengisi'
          else 'Tidak mengisi'
        end
      )
    )
    else '[]'::jsonb
  end;

  -- Masuk bahaya di > ambang, keluar baru di < ambang - 10 (OLD null saat INSERT).
  new.gas_high := new.type = 'safety' and coalesce(
    gas > public.gas_alert_ppm()
      or (gas >= public.gas_alert_ppm() - 10 and old.gas_high),
    false
  );

  new.has_alert := case new.type
    when 'safety' then new.gas_high or flame or public.device_is_active('safety_alarm')
    -- Masuk bahaya di < 68, keluar baru di >= 70.
    when 'energy' then coalesce(battery < 68 or (battery < 70 and old.has_alert), false)
    else false
  end;

  new.updated_at := now();
  return new;
end;
$$;

update public.subsystems set updated_at = now() where type = 'parking';

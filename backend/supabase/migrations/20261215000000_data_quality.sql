-- Smart House 1 — kualitas data riwayat & ambang peringatan.
-- Jalankan sekali di Supabase SQL Editor, SETELAH 20261214000000_history_stats.sql.
--
--  * sensor_readings.min_value/max_value: ekstrem selama jendela simpan bridge
--    (HISTORY_INTERVAL_SECONDS). `value` tetap pembacaan terakhir, jadi lonjakan
--    singkat (mis. gas bocor 30 detik) kini terekam di min/maks.
--  * sensor_readings.source: 'sensor' (ESP32), 'simulator' (npm run simulate),
--    'seed' (seed_demo_history.sql), agar data uji bisa dibedakan dan dihapus
--    tanpa menyentuh data asli. Baris lama dianggap 'sensor'.
--  * get_history: titik grafik di pusat waktu datanya, bukan di awal bucket
--    (sebelumnya tergambar maju setengah bucket, 6 jam pada periode 30 hari).
--  * get_history_stats: min/maks memakai ekstrem jendela.
--  * Baterai: histeresis 68/70. Kartu Energi merah dan notifikasi muncul saat
--    < 68%, merah bertahan sampai baterai kembali >= 70%. Sebelumnya kartu merah
--    di < 70 tanpa notifikasi, dan baterai yang naik-turun di sekitar 68%
--    memicu notifikasi baru tiap 30 detik.

alter table public.sensor_readings
  add column min_value double precision,
  add column max_value double precision,
  add column source text not null default 'sensor'
    check (source in ('sensor', 'simulator', 'seed'));

-- ---------------------------------------------------------------------------
-- RPC riwayat & statistik
-- ---------------------------------------------------------------------------

create or replace function public.get_history(p_subsystem text, p_days integer, p_buckets integer default 60)
returns table (parameter_name text, unit text, bucket timestamptz, value double precision)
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
         -- Pusat waktu data di bucket: tepat untuk bucket penuh maupun bucket
         -- pertama/terakhir yang hanya terisi sebagian.
         to_timestamp(avg(extract(epoch from r.recorded_at))::double precision) as bucket,
         round(avg(r.value)::numeric, 1)::double precision as value
  from public.sensor_readings r
  cross join params p
  where r.subsystem = p_subsystem
    and r.recorded_at >= now() - make_interval(days => p.days)
  group by r.parameter_name,
           r.unit,
           date_bin(
             make_interval(secs => greatest(60, p.days * 86400 / p.buckets)),
             r.recorded_at,
             timestamptz '2000-01-01'
           )
  order by 1, 3;
$$;

create or replace function public.get_history_stats(p_subsystem text, p_days integer)
returns table (
  parameter_name text,
  sample_count   bigint,
  avg_value      double precision,
  min_value      double precision,
  max_value      double precision,
  last_at        timestamptz
)
language sql
stable
security invoker
set search_path = ''
as $$
  select r.parameter_name,
         count(*),
         round(avg(r.value)::numeric, 1)::double precision,
         min(coalesce(r.min_value, r.value)),
         max(coalesce(r.max_value, r.value)),
         max(r.recorded_at)
  from public.sensor_readings r
  where r.subsystem = p_subsystem
    and r.recorded_at >= now() - make_interval(days => least(greatest(p_days, 1), 30))
  group by r.parameter_name;
$$;

-- ---------------------------------------------------------------------------
-- Kartu dashboard: sama dengan init, kecuali has_alert Energi (histeresis)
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
        coalesce(r ->> 'slots_used', '-') || '/' || coalesce(r ->> 'slots_total', '2'),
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

  new.has_alert := case new.type
    when 'safety' then coalesce(gas > 230, false) or flame or public.device_is_active('safety_alarm')
    -- Masuk bahaya di < 68, keluar baru di >= 70 (OLD bernilai null saat INSERT).
    when 'energy' then coalesce(battery < 68 or (battery < 70 and old.has_alert), false)
    else false
  end;

  new.updated_at := now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Notifikasi: sama dengan init, kecuali baterai mengikuti has_alert Energi
-- ---------------------------------------------------------------------------

create or replace function public.detect_alerts()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  new_gas     numeric := (new.readings ->> 'gas_ppm')::numeric;
  old_gas     numeric := (old.readings ->> 'gas_ppm')::numeric;
  new_flame   boolean := coalesce((new.readings ->> 'flame')::boolean, false);
  old_flame   boolean := coalesce((old.readings ->> 'flame')::boolean, false);
  new_battery numeric := (new.readings ->> 'battery_pct')::numeric;
begin
  if new.type = 'safety' then
    if coalesce(new_gas > 230, false) and not coalesce(old_gas > 230, false) then
      perform public.push_alert(
        'high_gas',
        'Peringatan Kadar Gas Tinggi!',
        format('Sensor keamanan membaca kadar gas %s ppm (> 230 ppm).', round(new_gas)),
        'safety',
        'critical'
      );
    end if;
    if new_flame and not old_flame then
      perform public.push_alert(
        'flame',
        'Api Terdeteksi!',
        'Sensor api pada subsistem keamanan mendeteksi nyala api.',
        'safety',
        'critical'
      );
    end if;
  end if;

  -- Sekali per kejadian: has_alert Energi baru menyala lagi setelah baterai >= 70.
  if new.type = 'energy' and new.has_alert and not old.has_alert then
    perform public.push_alert(
      'low_battery',
      'Kapasitas Baterai Rendah',
      format('Baterai sistem berada di %s%%. Periksa pengisian panel surya.', round(new_battery)),
      'energy',
      'warning'
    );
  end if;

  if old.is_online and not new.is_online then
    perform public.push_alert(
      new.type || '_offline',
      format('Subsistem %s Offline', new.title),
      'Perangkat ESP32 subsistem ini tidak merespons koneksi.',
      new.type,
      'warning'
    );
  end if;

  return null;
end;
$$;

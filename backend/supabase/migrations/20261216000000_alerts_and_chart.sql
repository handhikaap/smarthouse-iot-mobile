-- Smart House 1 — ambang gas terpusat, histeresis gas, dan data grafik lengkap.
-- Jalankan sekali di Supabase SQL Editor, SETELAH 20261215000000_data_quality.sql.
--
--  * gas_alert_ppm(): satu-satunya sumber ambang gas (230 ppm) untuk kartu,
--    notifikasi, dan garis "batas bahaya" grafik di aplikasi.
--  * subsystems.gas_high: histeresis gas. Bahaya mulai saat > 230 dan baru
--    selesai saat < 220, jadi gas yang naik-turun di sekitar 230 hanya memicu
--    satu notifikasi per kejadian (sebelumnya satu tiap 30 detik).
--  * Kartu Energi: menampilkan tegangan panel surya.
--  * get_history: min/maks per bucket (pita rentang di grafik agar puncak tidak
--    hilang dalam rata-rata) dan bucket sejajar zona waktu pengguna.
--  * get_history_stats: menyertakan ambang bahaya parameter (alert_above).

create function public.gas_alert_ppm()
returns numeric
language sql
immutable
set search_path = ''
as $$ select 230::numeric $$;

alter table public.subsystems
  add column gas_high boolean not null default false;

-- ---------------------------------------------------------------------------
-- Kartu dashboard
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

-- ---------------------------------------------------------------------------
-- Notifikasi
-- ---------------------------------------------------------------------------

create or replace function public.detect_alerts()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  new_gas     numeric := (new.readings ->> 'gas_ppm')::numeric;
  new_flame   boolean := coalesce((new.readings ->> 'flame')::boolean, false);
  old_flame   boolean := coalesce((old.readings ->> 'flame')::boolean, false);
  new_battery numeric := (new.readings ->> 'battery_pct')::numeric;
begin
  if new.type = 'safety' then
    -- Sekali per kejadian: gas_high baru menyala lagi setelah gas < ambang - 10.
    if new.gas_high and not old.gas_high then
      perform public.push_alert(
        'high_gas',
        'Peringatan Kadar Gas Tinggi!',
        format(
          'Sensor keamanan membaca kadar gas %s ppm (> %s ppm).',
          round(new_gas),
          public.gas_alert_ppm()
        ),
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

-- Susun ulang kartu sekarang (tegangan panel, gas_high) tanpa menunggu telemetri.
update public.subsystems set updated_at = now();

-- ---------------------------------------------------------------------------
-- RPC riwayat (tipe hasil berubah, jadi dibuat ulang)
-- ---------------------------------------------------------------------------

drop function public.get_history(text, integer, integer);

-- p_utc_offset_minutes: zona waktu pengguna (WIB = 420), agar batas bucket
-- jatuh di tengah malam/jam bulat waktu lokal, bukan waktu UTC.
create function public.get_history(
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
         -- Pusat waktu data di bucket (tepat juga untuk bucket yang terisi sebagian).
         to_timestamp(avg(extract(epoch from r.recorded_at))::double precision) as bucket,
         round(avg(r.value)::numeric, 1)::double precision as value,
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
  parameter_name text,
  sample_count   bigint,
  avg_value      double precision,
  min_value      double precision,
  max_value      double precision,
  last_at        timestamptz,
  alert_above    double precision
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
         max(r.recorded_at),
         -- Nama parameter ditetapkan bridge (HISTORY_SERIES gas_ppm).
         case when p_subsystem = 'safety' and r.parameter_name = 'Kadar Gas'
              then public.gas_alert_ppm()::double precision end
  from public.sensor_readings r
  where r.subsystem = p_subsystem
    and r.recorded_at >= now() - make_interval(days => least(greatest(p_days, 1), 30))
  group by r.parameter_name;
$$;

revoke execute on function public.get_history_stats(text, integer) from public, anon;
grant execute on function public.get_history_stats(text, integer) to authenticated;

-- Smart House 1 — sensor hujan pada subsistem Jemuran & Lampu.
-- Jalankan sekali di Supabase SQL Editor, SETELAH 20261217000000_audit_followups.sql.
--
-- Firmware jemuran memakai sensor hujan (telemetri rain_raw & wet), bukan DHT22.
--  * Kartu Jemuran & Lampu: menampilkan Cuaca (Hujan/Kering). Suhu & Kelembapan
--    hanya tampil bila dikirim ESP32, bukan '-' selamanya.
--  * Aturan otomatis jemuran disesuaikan dengan firmware.

-- Sama dengan 20261217, kecuali kartu laundry_light.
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
    when 'laundry_light' then
      -- Suhu & kelembapan opsional: hanya tampil bila ESP32 memasang DHT22.
      case when r ? 'temperature' then jsonb_build_array(
        public.metric('Suhu', round((r ->> 'temperature')::numeric, 1)::text, '°C')
      ) else '[]'::jsonb end
      || case when r ? 'humidity' then jsonb_build_array(
        public.metric('Kelembapan', round((r ->> 'humidity')::numeric)::text, '%')
      ) else '[]'::jsonb end
      || jsonb_build_array(
        public.metric('Cuaca', case (r ->> 'wet')::boolean when true then 'Hujan' when false then 'Kering' end),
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

-- Memicu penyusunan ulang kartu Jemuran & Lampu (trigger devices_refresh_subsystem).
update public.devices
set automation_rule = 'Masuk otomatis saat sensor mendeteksi hujan'
where id = 'clothesline';

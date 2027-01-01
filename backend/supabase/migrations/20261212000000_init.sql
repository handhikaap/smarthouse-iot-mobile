-- Smart House 1 — skema awal Supabase.
-- Jalankan sekali di Supabase SQL Editor (atau `supabase db push`).
--
-- Prinsip:
--   * Hanya bridge worker (service_role) yang menulis telemetri & status perangkat.
--   * Mobile & web (role authenticated) membaca semua data, menulis perintah
--     ke device_commands, dan menandai notifikasi sudah dibaca.
--   * Kartu dashboard (metrics, has_alert) disusun oleh trigger di database,
--     jadi mobile dan web menampilkan hal yang sama tanpa logika ganda.

-- ---------------------------------------------------------------------------
-- Profil pengguna
-- ---------------------------------------------------------------------------
create table public.profiles (
  id         uuid primary key references auth.users (id) on delete cascade,
  name       text not null default '',
  role       text not null default 'Anggota Kelompok 4',
  created_at timestamptz not null default now()
);

create function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, name)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'name', split_part(new.email, '@', 1))
  );
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------------
-- Subsistem (satu baris per subsistem, berisi pembacaan terbaru)
-- ---------------------------------------------------------------------------
create table public.subsystems (
  type         text primary key
               check (type in ('parking', 'laundry_light', 'safety', 'energy')),
  title        text not null,
  is_online    boolean not null default false,
  has_alert    boolean not null default false,
  -- Nilai mentah terakhir dari ESP32, mis. {"temperature": 28.4, "humidity": 68}
  readings     jsonb not null default '{}'::jsonb,
  -- Disusun otomatis oleh trigger: [{label, value, unit}, ...]
  metrics      jsonb not null default '[]'::jsonb,
  last_seen_at timestamptz,
  updated_at   timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Aktuator
-- ---------------------------------------------------------------------------
create table public.devices (
  id                    text primary key
                        check (id in ('parking_gate', 'clothesline', 'house_lamp', 'safety_alarm')),
  subsystem             text not null references public.subsystems (type),
  name                  text not null,
  is_auto_mode          boolean not null default true,
  automation_rule       text not null default '',
  is_active             boolean not null default false,
  active_label          text not null,
  inactive_label        text not null,
  action_on_label       text not null,
  action_off_label      text not null,
  requires_confirmation boolean not null default false,
  updated_at            timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Perintah ke aktuator. Tabel ini sekaligus menjadi Riwayat Controlling.
-- ---------------------------------------------------------------------------
create table public.device_commands (
  id               uuid primary key default gen_random_uuid(),
  device_id        text not null references public.devices (id),
  target_active    boolean,
  target_auto_mode boolean,
  command_label    text not null,
  status           text not null default 'sending'
                   check (status in ('sending', 'success', 'failed')),
  actor            text not null default 'Mobile App',
  requested_by     uuid references auth.users (id) on delete set null default auth.uid(),
  error            text,
  created_at       timestamptz not null default now(),
  completed_at     timestamptz,
  check (target_active is not null or target_auto_mode is not null)
);

create index device_commands_created_at_idx on public.device_commands (created_at desc);
create index device_commands_sending_idx on public.device_commands (created_at)
  where status = 'sending';

create view public.control_logs
with (security_invoker = true)
as
select c.id,
       d.name as device_name,
       c.command_label,
       c.created_at,
       c.status,
       c.actor
from public.device_commands c
join public.devices d on d.id = c.device_id;

-- ---------------------------------------------------------------------------
-- Riwayat sensor (untuk grafik 1/3/7/14/30 hari)
-- ---------------------------------------------------------------------------
create table public.sensor_readings (
  id             bigint generated always as identity primary key,
  subsystem      text not null references public.subsystems (type),
  parameter_name text not null,
  unit           text not null default '',
  value          double precision not null,
  recorded_at    timestamptz not null default now()
);

create index sensor_readings_subsystem_time_idx
  on public.sensor_readings (subsystem, recorded_at desc);

-- ---------------------------------------------------------------------------
-- Notifikasi
-- ---------------------------------------------------------------------------
create table public.notifications (
  id         uuid primary key default gen_random_uuid(),
  alert_key  text,
  title      text not null,
  message    text not null,
  subsystem  text not null references public.subsystems (type),
  severity   text not null check (severity in ('critical', 'warning', 'info')),
  is_read    boolean not null default false,
  created_at timestamptz not null default now()
);

create index notifications_created_at_idx on public.notifications (created_at desc);
create index notifications_alert_key_idx on public.notifications (alert_key, created_at desc);

-- ===========================================================================
-- Fungsi bantu
-- ===========================================================================

create function public.metric(p_label text, p_value text, p_unit text default '')
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select jsonb_build_object(
    'label', p_label,
    'value', coalesce(p_value, '-'),
    'unit', coalesce(p_unit, '')
  );
$$;

create function public.device_state_label(p_device_id text)
returns text
language sql
stable
set search_path = ''
as $$
  select case when d.is_active then d.active_label else d.inactive_label end
  from public.devices d
  where d.id = p_device_id;
$$;

create function public.device_is_active(p_device_id text)
returns boolean
language sql
stable
set search_path = ''
as $$
  select coalesce((select d.is_active from public.devices d where d.id = p_device_id), false);
$$;

-- Menambah notifikasi, kecuali notifikasi dengan kunci yang sama sudah ada
-- dalam 30 detik terakhir (anti-spam, sama seperti versi mock).
create function public.push_alert(
  p_key text,
  p_title text,
  p_message text,
  p_subsystem text,
  p_severity text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if exists (
    select 1 from public.notifications n
    where n.alert_key = p_key
      and n.created_at > now() - interval '30 seconds'
  ) then
    return;
  end if;

  insert into public.notifications (alert_key, title, message, subsystem, severity)
  values (p_key, p_title, p_message, p_subsystem, p_severity);
end;
$$;

revoke execute on function public.push_alert(text, text, text, text, text)
  from public, anon, authenticated;

-- ===========================================================================
-- Trigger: menyusun kartu dashboard dari pembacaan mentah + status aktuator
-- ===========================================================================

create function public.compose_subsystem()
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
    when 'energy' then coalesce(battery < 70, false)
    else false
  end;

  new.updated_at := now();
  return new;
end;
$$;

create trigger subsystems_compose
  before insert or update on public.subsystems
  for each row execute function public.compose_subsystem();

-- Saat status aktuator berubah, susun ulang kartu subsistemnya.
create function public.touch_device()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create trigger devices_touch
  before update on public.devices
  for each row execute function public.touch_device();

create function public.refresh_subsystem_from_device()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  update public.subsystems set updated_at = now() where type = new.subsystem;
  return null;
end;
$$;

create trigger devices_refresh_subsystem
  after insert or update on public.devices
  for each row execute function public.refresh_subsystem_from_device();

-- ===========================================================================
-- Trigger: notifikasi otomatis saat kondisi berubah menjadi bahaya
-- (hanya saat transisi normal -> bahaya, ditambah jeda 30 detik)
-- ===========================================================================

create function public.detect_alerts()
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
  old_battery numeric := (old.readings ->> 'battery_pct')::numeric;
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

  if new.type = 'energy'
     and coalesce(new_battery < 68, false)
     and not coalesce(old_battery < 68, false) then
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

create trigger subsystems_detect_alerts
  after update on public.subsystems
  for each row execute function public.detect_alerts();

-- ===========================================================================
-- Trigger: melengkapi perintah baru (label & aturan mode manual)
-- ===========================================================================

create function public.prepare_command()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  d public.devices%rowtype;
begin
  select * into d from public.devices where id = new.device_id;

  -- Sesuai kontrak: perintah aksi langsung memindahkan perangkat ke mode manual.
  if new.target_active is not null and new.target_auto_mode is null then
    new.target_auto_mode := false;
  end if;

  if new.command_label is null then
    new.command_label := case
      when new.target_active is true then d.action_on_label
      when new.target_active is false then d.action_off_label
      when new.target_auto_mode then 'Aktifkan Mode Otomatis'
      else 'Ubah ke Mode Manual'
    end;
  end if;

  return new;
end;
$$;

create trigger device_commands_prepare
  before insert on public.device_commands
  for each row execute function public.prepare_command();

create function public.alert_on_alarm_command()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.status = 'success'
     and old.status is distinct from 'success'
     and new.device_id = 'safety_alarm'
     and new.target_active is true then
    perform public.push_alert(
      'alarm_manual',
      'Sirine Alarm Darurat Aktif',
      format('Sirine keamanan diaktifkan secara manual melalui %s.', new.actor),
      'safety',
      'critical'
    );
  end if;
  return null;
end;
$$;

create trigger device_commands_alarm_alert
  after update on public.device_commands
  for each row execute function public.alert_on_alarm_command();

-- ===========================================================================
-- RPC: riwayat sensor yang sudah diringkas per interval (maks ~60 titik)
-- ===========================================================================

create function public.get_history(p_subsystem text, p_days integer, p_buckets integer default 60)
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
         date_bin(
           make_interval(secs => greatest(60, p.days * 86400 / p.buckets)),
           r.recorded_at,
           timestamptz '2000-01-01'
         ) as bucket,
         round(avg(r.value)::numeric, 1)::double precision as value
  from public.sensor_readings r
  cross join params p
  where r.subsystem = p_subsystem
    and r.recorded_at >= now() - make_interval(days => p.days)
  group by 1, 2, 3
  order by 1, 3;
$$;

-- ===========================================================================
-- Row Level Security
-- ===========================================================================

alter table public.profiles        enable row level security;
alter table public.subsystems      enable row level security;
alter table public.devices         enable row level security;
alter table public.device_commands enable row level security;
alter table public.sensor_readings enable row level security;
alter table public.notifications   enable row level security;

create policy "profil sendiri dapat dibaca" on public.profiles
  for select to authenticated using ((select auth.uid()) = id);
create policy "profil sendiri dapat diubah" on public.profiles
  for update to authenticated using ((select auth.uid()) = id) with check ((select auth.uid()) = id);

create policy "pengguna masuk dapat membaca" on public.subsystems
  for select to authenticated using (true);
create policy "pengguna masuk dapat membaca" on public.devices
  for select to authenticated using (true);
create policy "pengguna masuk dapat membaca" on public.sensor_readings
  for select to authenticated using (true);
create policy "pengguna masuk dapat membaca" on public.device_commands
  for select to authenticated using (true);
create policy "pengguna masuk dapat membaca" on public.notifications
  for select to authenticated using (true);

create policy "pengguna masuk dapat mengirim perintah" on public.device_commands
  for insert to authenticated
  with check (
    status = 'sending'
    and completed_at is null
    and requested_by = (select auth.uid())
  );

create policy "pengguna masuk dapat menandai dibaca" on public.notifications
  for update to authenticated using (true) with check (true);

-- Batasi kolom yang boleh ditulis klien.
revoke insert, update, delete on public.device_commands from anon, authenticated;
grant insert (device_id, target_active, target_auto_mode, actor) on public.device_commands to authenticated;

revoke insert, update, delete on public.notifications from anon, authenticated;
grant update (is_read) on public.notifications to authenticated;

revoke update on public.profiles from anon, authenticated;
grant update (name) on public.profiles to authenticated;

revoke insert, update, delete on public.subsystems, public.devices, public.sensor_readings
  from anon, authenticated;

-- ===========================================================================
-- Realtime (web & mobile bisa subscribe perubahan tabel ini)
-- ===========================================================================

alter publication supabase_realtime
  add table public.subsystems, public.devices, public.device_commands, public.notifications;

-- ===========================================================================
-- Data awal: 4 subsistem dan 4 aktuator
-- ===========================================================================

insert into public.subsystems (type, title) values
  ('parking', 'Parkiran'),
  ('laundry_light', 'Jemuran & Lampu'),
  ('safety', 'Keamanan'),
  ('energy', 'Energi');

insert into public.devices
  (id, subsystem, name, is_auto_mode, automation_rule, is_active,
   active_label, inactive_label, action_on_label, action_off_label, requires_confirmation)
values
  ('parking_gate', 'parking', 'Palang Parkir', true,
   'Buka otomatis saat sensor mendeteksi kendaraan masuk', false,
   'Terbuka', 'Tertutup', 'Buka Palang', 'Tutup Palang', true),
  ('clothesline', 'laundry_light', 'Jemuran Pakaian', true,
   'Masuk otomatis saat kelembapan > 75% atau hujan', true,
   'Keluar', 'Masuk', 'Keluarkan', 'Masukkan', false),
  ('house_lamp', 'laundry_light', 'Lampu LED Rumah', false,
   'Menyala otomatis saat kondisi sekitar gelap / malam', true,
   'ON', 'OFF', 'Nyalakan', 'Matikan', false),
  ('safety_alarm', 'safety', 'Alarm Darurat', true,
   'Sirine aktif otomatis saat gas > 230 ppm atau ada api', false,
   'ON', 'OFF', 'Uji Sirine', 'Reset Alarm', true);

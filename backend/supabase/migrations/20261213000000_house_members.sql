-- Smart House 1 — hanya anggota rumah yang boleh membaca data dan mengirim perintah.
-- Jalankan sekali di Supabase SQL Editor, SETELAH 20261212000000_init.sql.
--
-- Sebelumnya semua policy memberi akses ke role `authenticated`, sehingga siapa
-- pun yang mendaftar sendiri lewat /auth/v1/signup (memakai publishable key dari
-- APK/web) bisa membuka palang parkir atau mematikan sirine. Sekarang akun harus
-- tercatat di `house_members` lebih dulu. Matikan juga pendaftaran publik:
-- Authentication -> Sign In / Providers -> "Allow new users to sign up" = OFF.

-- ---------------------------------------------------------------------------
-- Daftar anggota rumah (hanya diubah oleh admin lewat SQL Editor / Table Editor)
-- ---------------------------------------------------------------------------
create table public.house_members (
  user_id  uuid primary key references auth.users (id) on delete cascade,
  added_at timestamptz not null default now()
);

alter table public.house_members enable row level security;

-- Aplikasi hanya boleh memeriksa keanggotaannya sendiri.
create policy "anggota dapat melihat keanggotaannya sendiri" on public.house_members
  for select to authenticated using ((select auth.uid()) = user_id);

revoke insert, update, delete on public.house_members from anon, authenticated;

-- Security invoker: cukup membaca baris milik sendiri, yang diizinkan policy di atas.
create function public.is_house_member()
returns boolean
language sql
stable
set search_path = ''
as $$
  select exists (
    select 1 from public.house_members m where m.user_id = (select auth.uid())
  );
$$;

revoke execute on function public.is_house_member() from public, anon;
grant execute on function public.is_house_member() to authenticated;

-- ---------------------------------------------------------------------------
-- Ganti policy "semua pengguna masuk" menjadi "anggota rumah"
-- ---------------------------------------------------------------------------
drop policy "pengguna masuk dapat membaca" on public.subsystems;
drop policy "pengguna masuk dapat membaca" on public.devices;
drop policy "pengguna masuk dapat membaca" on public.sensor_readings;
drop policy "pengguna masuk dapat membaca" on public.device_commands;
drop policy "pengguna masuk dapat membaca" on public.notifications;
drop policy "pengguna masuk dapat mengirim perintah" on public.device_commands;
drop policy "pengguna masuk dapat menandai dibaca" on public.notifications;

create policy "anggota rumah dapat membaca" on public.subsystems
  for select to authenticated using ((select public.is_house_member()));
create policy "anggota rumah dapat membaca" on public.devices
  for select to authenticated using ((select public.is_house_member()));
create policy "anggota rumah dapat membaca" on public.sensor_readings
  for select to authenticated using ((select public.is_house_member()));
create policy "anggota rumah dapat membaca" on public.device_commands
  for select to authenticated using ((select public.is_house_member()));
create policy "anggota rumah dapat membaca" on public.notifications
  for select to authenticated using ((select public.is_house_member()));

create policy "anggota rumah dapat mengirim perintah" on public.device_commands
  for insert to authenticated
  with check (
    (select public.is_house_member())
    and status = 'sending'
    and completed_at is null
    and requested_by = (select auth.uid())
  );

create policy "anggota rumah dapat menandai dibaca" on public.notifications
  for update to authenticated
  using ((select public.is_house_member()))
  with check ((select public.is_house_member()));

-- ---------------------------------------------------------------------------
-- Anggota awal: akun yang SUDAH ada saat migrasi ini dijalankan.
-- Periksa dulu Authentication -> Users: hapus akun yang tidak dikenal sebelum
-- menjalankan baris ini, karena semua akun yang ada akan menjadi anggota.
-- ---------------------------------------------------------------------------
insert into public.house_members (user_id)
select id from auth.users
on conflict do nothing;

-- Menambah anggota baru nanti (setelah membuat user di Authentication -> Users):
--   insert into public.house_members (user_id)
--   select id from auth.users where email = 'nama@contoh.com';
-- Mencabut anggota:
--   delete from public.house_members
--   where user_id = (select id from auth.users where email = 'nama@contoh.com');

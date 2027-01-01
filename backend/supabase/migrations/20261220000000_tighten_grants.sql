-- Smart House 1 — kembalikan izin tulis klien ke tingkat kolom.
-- Jalankan sekali di Supabase SQL Editor, SETELAH 20261219000000_web_command_grants.sql.
--
-- Database online ternyata memberi `authenticated` izin tulis tingkat tabel:
-- isi notifikasi dan profiles.role bisa diubah klien. REVOKE tingkat tabel juga
-- mencabut izin per kolom, jadi izin kolom diberikan ulang di sini.
revoke insert on public.device_commands from anon, authenticated;
grant insert (device_id, target_active, target_auto_mode, actor, command_label, status, requested_by)
  on public.device_commands to authenticated;

revoke update on public.notifications from anon, authenticated;
grant update (is_read) on public.notifications to authenticated;

revoke update on public.profiles from anon, authenticated;
grant update (name) on public.profiles to authenticated;

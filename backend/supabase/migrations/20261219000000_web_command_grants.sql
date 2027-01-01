-- Smart House 1 — izinkan website mengirim perintah kontrol.
-- Jalankan sekali di Supabase SQL Editor, SETELAH 20261218000000_rain_sensor.sql.
--
-- SmartHouseWeb ikut mengirim command_label, status, dan requested_by, sehingga
-- insert-nya ditolak ("permission denied"). Isinya tetap dibatasi policy "anggota
-- rumah dapat mengirim perintah": status harus 'sending' dan requested_by harus
-- akun pengirim sendiri.
grant insert (command_label, status, requested_by) on public.device_commands to authenticated;

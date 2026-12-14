# Smart House 1 — Backend (Kelompok 4)

Backend untuk aplikasi mobile (`smarthouse-iot-mobile`) dan website Smart House 1.

```
ESP32 ──MQTT──► HiveMQ Cloud ◄──MQTT── bridge (Node.js, folder bridge/)
                                          │ service_role
                                          ▼
                                   Supabase (Postgres + Auth + Realtime)
                                     ▲                    ▲
                             Mobile (Flutter)        Website
```

| Folder | Isi |
|---|---|
| `supabase/migrations/` | Skema tabel, trigger (kartu dashboard & notifikasi otomatis), RLS, data awal |
| `supabase/seed_demo_history.sql` | Opsional: 30 hari data sensor palsu agar grafik tidak kosong |
| `bridge/` | Jembatan MQTT ↔ Supabase + simulator ESP32 |
| `docs/MQTT_TOPICS.md` | Kontrak topik & payload untuk tim firmware ESP32 |

## Cara kerja singkat

- **Telemetri**: ESP32 publish JSON → bridge menyimpan nilai terbaru ke `subsystems.readings` dan riwayat ke `sensor_readings` (maks. sekali per menit). Trigger database menyusun kartu dashboard (`metrics`, `has_alert`) dan membuat notifikasi saat ambang bahaya terlewati.
- **Perintah**: app/web menambah baris ke `device_commands` (status `sending`) → bridge menerimanya lewat Realtime → publish ke `.../device/{id}/set` → ESP32 membalas `.../ack` → bridge mengubah status menjadi `success`/`failed`. Tanpa ack 10 detik → `failed`.
- **Online/offline**: Last Will MQTT, ditambah cadangan "tidak ada telemetri 60 detik".
- **Riwayat Controlling** = view `control_logs` (gabungan `device_commands` + `devices`).

## Setup (sekali)

### 1. Supabase
1. Buat project di [supabase.com](https://supabase.com) (gratis).
2. **SQL Editor** → tempel isi `supabase/migrations/20261212000000_init.sql` → *Run*, lalu `supabase/migrations/20261213000000_house_members.sql` → *Run*, lalu `supabase/migrations/20261214000000_history_stats.sql` → *Run*.
3. (Opsional) jalankan juga `supabase/seed_demo_history.sql`.
4. **Authentication → Sign In / Providers → "Allow new users to sign up" = OFF** (wajib). Publishable key ikut terbawa di APK/web, jadi tanpa ini siapa pun bisa mendaftar sendiri.
5. **Authentication → Users → Add user** → buat akun untuk tiap anggota (centang *Auto Confirm User*).
   Nama yang tampil di aplikasi: isi *User Metadata* `{"name": "Handhika Adhitya"}` saat membuat user, atau ubah kolom `name` di tabel `profiles`.
6. **Daftarkan sebagai anggota rumah** (SQL Editor) — akun yang belum terdaftar tidak bisa membaca data atau mengirim perintah:
   ```sql
   insert into public.house_members (user_id)
   select id from auth.users where email = 'nama@contoh.com';
   ```
7. **Project Settings → API Keys**: catat *Project URL*, *publishable key* (untuk app & web), dan *secret / service_role key* (hanya untuk bridge).

### 2. Broker MQTT (HiveMQ Cloud)
1. Daftar di [hivemq.com/mqtt/cloud-broker](https://www.hivemq.com/mqtt/cloud-broker/) → buat cluster *Serverless* (gratis).
2. **Access Management** → buat kredensial: satu untuk bridge, satu per ESP32. Jangan bagikan satu kredensial ke semua perangkat.
3. Bila paket broker mendukung izin per topik, batasi tiap kredensial agar satu ESP32 yang dibongkar tidak bisa memalsukan subsistem lain:

   | Kredensial | Publish | Subscribe |
   |---|---|---|
   | bridge | `smarthouse/{house}/device/+/set` | `smarthouse/{house}/#` |
   | ESP32 subsistem X | `smarthouse/{house}/X/telemetry`, `.../X/status`, `.../device/{perangkat X}/ack`, `.../device/{perangkat X}/state` | `smarthouse/{house}/device/{perangkat X}/set` |

   Hanya bridge yang boleh publish ke `.../set`. Bridge juga menolak ack dari perangkat yang bukan pemilik perintah.
4. Catat host cluster (mis. `abc123.s1.eu.hivemq.cloud`), port TLS `8883`. Firmware ESP32 harus memakai TLS (`WiFiClientSecure`) ke port ini.

**Jangan memakai broker publik tanpa login** (mis. `broker.hivemq.com:1883`): siapa pun yang tahu atau menebak topik bisa memalsukan sensor dan menggerakkan palang/sirine. Bridge menolak jalan bila `MQTT_URL` di internet tidak memakai `mqtts://` atau kredensial kosong; `ALLOW_INSECURE_MQTT=true` melewati pemeriksaan ini, hanya untuk demo darurat.

Untuk uji lokal tanpa internet, Mosquitto juga bisa: `mqtt://localhost:1883` (diizinkan tanpa TLS karena hanya bisa diakses dari laptop sendiri).

### 3. Bridge
```bash
cd bridge
npm install
cp .env.example .env      # lalu isi
npm start                 # jalankan bridge
npm run simulate          # (terminal lain) simulasi 4 ESP32
```

Bridge harus selalu menyala selama demo. Untuk deploy: Railway / Render (*Background Worker*), start command `npm start`, isi variabel dari `.env`.

## Verifikasi alur lengkap

1. `npm start` lalu `npm run simulate` → di Supabase **Table Editor → subsystems**, kolom `readings` berubah tiap beberapa detik dan `is_online = true`.
2. Jalankan aplikasi mobile dengan kredensial Supabase → Dashboard menampilkan nilai simulasi (refresh tiap 5 detik).
3. Tab Kontrol → tekan *Matikan* pada Lampu → status *Mengirim* lalu *Berhasil*; log bridge & simulator menampilkan perintahnya.
4. `SIM_FAIL_RATE=1 npm run simulate` → perintah berakhir *Gagal*.
5. Hentikan simulator (Ctrl+C) → dalam beberapa detik keempat subsistem *offline* dan muncul notifikasi.

## Keamanan

- `service_role` / secret key **hanya** di `.env` bridge (server). Jangan dimasukkan ke app atau web.
- RLS: hanya **anggota rumah** (`house_members`) yang bisa membaca data, mengirim perintah, dan menandai notifikasi dibaca. Akun yang login tapi belum terdaftar tidak mendapat apa pun. Penulisan sensor & status aktuator hanya oleh bridge.
- Pendaftaran publik Supabase harus OFF (Setup langkah 1.4), dan broker MQTT wajib TLS + kredensial per perangkat (Setup langkah 2).
- Status "dibaca" notifikasi bersifat bersama untuk satu rumah (bukan per pengguna).

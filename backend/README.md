# Smart House 1 — Backend (Kelompok 4)

Backend untuk aplikasi mobile (`smarthouse-iot-mobile`) dan website Smart House 1.

```
ESP32 ──MQTT/TLS 8883──► Mosquitto (laptop) ◄──localhost:1883── bridge (Node.js, folder bridge/)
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
| `firmware/jemuran_lampu/` | Firmware ESP32 Jemuran & Lampu; jadi contoh untuk subsistem lain |
| `firmware/garasi/` | Firmware ESP32 Pintu Garasi (subsistem `parking`, belum ada sensor slot) |
| `bridge/` | Jembatan MQTT ↔ Supabase + simulator ESP32 |
| `docs/MQTT_TOPICS.md` | Kontrak topik & payload untuk tim firmware ESP32 |

## Cara kerja singkat

- **Telemetri**: ESP32 publish JSON → bridge menyimpan nilai terbaru ke `subsystems.readings` dan riwayat ke `sensor_readings` (sekali per menit: nilai terakhir + min/maks menit itu, ditandai `source` sensor/simulator/seed). Trigger database menyusun kartu dashboard (`metrics`, `has_alert`) dan membuat notifikasi saat ambang bahaya terlewati.
- **Perintah**: app/web menambah baris ke `device_commands` (status `sending`) → bridge menerimanya lewat Realtime → publish ke `.../device/{id}/set` → ESP32 membalas `.../ack` → bridge mengubah status menjadi `success`/`failed`. Tanpa ack 10 detik → `failed`.
- **Online/offline**: Last Will MQTT, ditambah cadangan "tidak ada telemetri 60 detik".
- **Riwayat Controlling** = view `control_logs` (gabungan `device_commands` + `devices`).

## Setup (sekali)

### 1. Supabase
1. Buat project di [supabase.com](https://supabase.com) (gratis).
2. **SQL Editor** → tempel isi `supabase/migrations/20261212000000_init.sql` → *Run*, lalu `supabase/migrations/20261213000000_house_members.sql` → *Run*, lalu `supabase/migrations/20261214000000_history_stats.sql` → *Run*, lalu `supabase/migrations/20261215000000_data_quality.sql` → *Run*, lalu `supabase/migrations/20261216000000_alerts_and_chart.sql` → *Run*, lalu `supabase/migrations/20261217000000_audit_followups.sql` → *Run*, lalu `supabase/migrations/20261218000000_rain_sensor.sql` → *Run*, lalu `supabase/migrations/20261219000000_web_command_grants.sql` → *Run*, lalu `supabase/migrations/20261220000000_tighten_grants.sql` → *Run*. Jalankan migrasi **sebelum** memasang APK versi baru.
3. (Opsional) jalankan juga `supabase/seed_demo_history.sql`. Aman dijalankan ulang, dan hanya mengisi waktu sebelum data sensor pertama. Hapus lagi dengan `delete from public.sensor_readings where source = 'seed';`.
4. **Authentication → Sign In / Providers → "Allow new users to sign up" = OFF** (wajib). Publishable key ikut terbawa di APK/web, jadi tanpa ini siapa pun bisa mendaftar sendiri.
5. **Authentication → Users → Add user** → buat akun untuk tiap anggota (centang *Auto Confirm User*).
   Nama yang tampil di aplikasi: isi *User Metadata* `{"name": "Handhika Adhitya"}` saat membuat user, atau ubah kolom `name` di tabel `profiles`.
6. **Daftarkan sebagai anggota rumah** (SQL Editor) — akun yang belum terdaftar tidak bisa membaca data atau mengirim perintah:
   ```sql
   insert into public.house_members (user_id)
   select id from auth.users where email = 'nama@contoh.com';
   ```
7. **Project Settings → API Keys**: catat *Project URL*, *publishable key* (untuk app & web), dan *secret / service_role key* (hanya untuk bridge).

### 2. Broker MQTT (Mosquitto di laptop)
Broker berjalan di laptop yang sama dengan bridge. Bridge & simulator tersambung lewat `localhost:1883`; ESP32 lewat WiFi ke `<IP laptop>:8883` dengan TLS. Konfigurasinya ada di `mosquitto/`:

| File | Isi |
|---|---|
| `mosquitto.conf` | Wajib login; port 1883 hanya untuk laptop sendiri; port 8883 TLS untuk ESP32 |
| `acl` | Izin topik per kredensial (tabel di langkah 4) |
| `gen-certs.sh` | Membuat CA & sertifikat server TLS |
| `passwd`, `certs/`, `credentials.local.txt` | Dibuat di laptop, **tidak** di-commit |

1. Install [Mosquitto](https://mosquitto.org/download/). Service bawaannya memakai port 1883 dengan konfigurasi default (tanpa login), jadi matikan sekali, lalu buka port 8883 untuk ESP32 (PowerShell **Administrator**):
   ```powershell
   Stop-Service mosquitto; Set-Service mosquitto -StartupType Manual
   New-NetFirewallRule -DisplayName "Mosquitto TLS 8883" -Direction Inbound -Protocol TCP -LocalPort 8883 -Action Allow
   ```
2. **Sertifikat** (Git Bash, di folder `mosquitto/`): `bash gen-certs.sh <IP laptop di WiFi>`. Bagikan `certs/ca.crt` ke tim hardware untuk ditanam di firmware; `certs/ca.key` **jangan** dibagikan. Bila IP laptop berubah (WiFi lain), jalankan lagi dengan IP baru: CA-nya tetap, jadi ESP32 tidak perlu di-flash ulang.
3. **Kredensial**: satu per ESP32, plus bridge & simulator. Jangan bagikan satu kredensial ke semua perangkat.
   ```bash
   mosquitto_passwd -c passwd bridge      # -c hanya untuk yang pertama (membuat file baru)
   mosquitto_passwd passwd simulator
   mosquitto_passwd passwd esp32-parking  # lalu esp32-laundry-light, esp32-safety, esp32-energy
   ```
   Bagikan password tiap ESP32 hanya ke pemegang subsistemnya.
4. **Izin topik (wajib, sudah diatur di `acl`)**. Bridge tidak bisa tahu kredensial mana yang mengirim sebuah pesan, jadi tanpa batas ini satu ESP32 yang dibongkar (kredensialnya diambil dari flash) bisa membuka palang, menyalakan sirine, dan mengirim data gas/api palsu yang menutupi bahaya asli.

   | Kredensial | Publish | Subscribe |
   |---|---|---|
   | `bridge` | `smarthouse/{house}/device/+/set` | `smarthouse/{house}/#` |
   | `esp32-parking` | `.../parking/telemetry`, `.../parking/status`, `.../device/parking_gate/ack`, `.../device/parking_gate/state` | `.../device/parking_gate/set` |
   | `esp32-laundry-light` | `.../laundry_light/telemetry`, `.../laundry_light/status`, `ack` & `state` untuk `device/clothesline` dan `device/house_lamp` | `.../device/clothesline/set`, `.../device/house_lamp/set` |
   | `esp32-safety` | `.../safety/telemetry`, `.../safety/status`, `.../device/safety_alarm/ack`, `.../device/safety_alarm/state` | `.../device/safety_alarm/set` |
   | `esp32-energy` | `.../energy/telemetry`, `.../energy/status` | — |

   (`...` = `smarthouse/{house}`.) Hanya bridge yang boleh publish ke `.../set`.
5. **Jalankan broker** setiap demo, di terminal sendiri, sebelum bridge:
   ```bash
   cd mosquitto
   mosquitto -c mosquitto.conf -v
   ```
6. Di `bridge/.env`: `MQTT_URL=mqtt://localhost:1883`, `MQTT_USERNAME=bridge` + password-nya, dan `SIM_MQTT_USERNAME=simulator` + `SIM_MQTT_PASSWORD` (simulator berperan sebagai keempat ESP32, jadi tidak boleh memakai kredensial bridge).

ESP32 tersambung ke `<IP laptop>:8883` dengan TLS (`WiFiClientSecure` + `ca.crt`) dan kredensialnya sendiri; contoh kodenya di `docs/MQTT_TOPICS.md`.

**Jangan memakai broker publik tanpa login** (mis. `broker.hivemq.com:1883`): siapa pun yang tahu atau menebak topik bisa memalsukan sensor dan menggerakkan palang/sirine. Bridge menolak jalan bila `MQTT_URL` di luar laptop tidak memakai `mqtts://` atau kredensial kosong; `ALLOW_INSECURE_MQTT=true` melewati pemeriksaan ini, hanya untuk demo darurat.

### 3. Firmware ESP32 (Jemuran & Lampu)
1. Arduino IDE: pasang board **esp32** (Espressif) serta library **PubSubClient**, **ESP32Servo**, dan **ArduinoJson** 7.
2. Di `firmware/jemuran_lampu/`, salin `secrets.example.h` menjadi `secrets.h`, lalu isi WiFi, `HOUSE_ID`, IP laptop, password `esp32-laundry-light`, dan isi `ca.crt`. File ini tidak ikut ter-commit.
3. Upload, lalu buka Serial Monitor (115200): harus muncul `[MQTT] Terhubung`. Sesuaikan `BATAS_BASAH`/`BATAS_KERING` dengan sensor kalian.
4. Pintu Garasi: ikuti [`firmware/garasi/README.md`](firmware/garasi/README.md).
5. Untuk subsistem yang belum punya hardware: `SIM_ONLY=safety,energy npm run simulate` (tambahkan `parking` bila garasi belum dipasang).

### 4. Bridge
```bash
cd bridge
npm install
cp .env.example .env      # lalu isi
npm start                 # jalankan bridge
npm run simulate          # (terminal lain) simulasi 4 ESP32
```

Mosquitto dan bridge harus selalu menyala selama demo, di laptop yang sama (bridge tersambung ke broker lewat `localhost`).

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

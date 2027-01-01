# Pintu Garasi: menghubungkan ESP32 ke Supabase

```
ESP32 ──WiFi, TLS 8883──► Mosquitto (laptop) ──► bridge (laptop) ──► Supabase ──► aplikasi
```

ESP32 tidak mengirim langsung ke Supabase. Mosquitto dan bridge harus menyala di laptop, dan ESP32 harus berada di jaringan yang sama dengan laptop itu.

## 1. Siapkan Arduino IDE

- **Boards Manager**: pasang **esp32** (Espressif Systems).
- **Library Manager**: pasang **PubSubClient** (Nick O'Leary), **ESP32Servo**, dan **ArduinoJson** versi 7 (Benoit Blanchon).
- **Tools → Board → esp32 → ESP32 Dev Module** (bukan Arduino Uno), lalu pilih port COM di **Tools → Port**.

Servo: kabel sinyal ke **GPIO 13**. GND servo dan GND ESP32 harus tersambung.

## 2. Buat `secrets.h`

Salin `secrets.example.h` menjadi `secrets.h` di folder ini. Di PowerShell, dari folder `backend/firmware/garasi`:

```powershell
Copy-Item secrets.example.h secrets.h
```

| Isian | Nilai |
|---|---|
| `WIFI_SSID`, `WIFI_PASS` | WiFi **2.4 GHz** di jaringan yang sama dengan laptop |
| `HOUSE_ID` | Sama persis dengan `HOUSE_ID` di `backend/bridge/.env` |
| `MQTT_HOST` | IP laptop: jalankan `ipconfig`, lihat *IPv4 Address* di bagian *Wi-Fi* |
| `MQTT_USER` | `esp32-parking` (sudah terisi) |
| `MQTT_PASS` | Password `esp32-parking`; minta ke tim backend |
| `BROKER_CA` | Seluruh isi `backend/mosquitto/certs/ca.crt`, termasuk baris `BEGIN` dan `END` |

`secrets.h` berisi password dan sudah masuk `.gitignore`. Jangan di-commit, dan jangan pernah membagikan `ca.key`.

## 3. Nyalakan Mosquitto dan bridge

Buka dua terminal dari folder `backend`, dan biarkan keduanya menyala:

```bash
# Terminal 1
cd mosquitto
mosquitto -c mosquitto.conf -v
```

```bash
# Terminal 2
cd bridge
npm start
```

Bridge siap bila muncul `[mqtt] terhubung` dan `[realtime] SUBSCRIBED`. Setup pertama kali ada di [README backend](../../README.md).

## 4. Upload dan periksa

1. Buka `garasi.ino`, lalu klik **Upload**.
2. Buka **Serial Monitor** (115200). Harus muncul `[MQTT] Terhubung, IP ESP32: ...`.
3. Log bridge harus menampilkan `[status] parking online`.
4. Di Supabase, **Table Editor → subsystems**, baris `parking`: `is_online` = `true` dan `last_seen_at` terus berubah.
5. Tekan **Buka Palang** di aplikasi. Servo bergerak ke 90° dan status perintah menjadi *Berhasil*.

Ketik `B` (buka) atau `T` (tutup) di Serial Monitor untuk menguji servo tanpa WiFi.

## Mengatasi masalah

Periksa berurutan: masalah yang di atas menyebabkan masalah di bawahnya.

### `secrets.h` belum ada

Gejala: kompilasi gagal dengan `secrets.h: No such file or directory`. Ulangi langkah 2, lalu upload lagi. Pastikan namanya bukan `secrets.h.txt`.

### ESP32 tidak tersambung ke Mosquitto (port 8883)

Periksa dari laptop, di PowerShell. Bila tidak ada hasil, ESP32 belum tersambung:

```powershell
Get-NetTCPConnection -LocalPort 8883 -State Established
```

Lalu cocokkan dengan tulisan di Serial Monitor:

| Serial Monitor | Penyebab dan solusi |
|---|---|
| `WiFi berhasil terhubung!` | Masih firmware lama tanpa MQTT. Upload `garasi.ino` dari folder ini |
| Tidak ada baris `[MQTT]` | WiFi belum tersambung. Periksa nama dan password WiFi, dan pastikan 2.4 GHz |
| `[MQTT] Gagal, rc=-2` atau `rc=-4` | Laptop tidak terjangkau atau TLS gagal. Lihat daftar di bawah |
| `[MQTT] Gagal, rc=4` atau `rc=5` | Login ditolak. Periksa `MQTT_USER` dan `MQTT_PASS` |
| `[MQTT] Terhubung`, tetapi perintah di atas kosong | ESP32 tersambung ke laptop lain. Periksa `MQTT_HOST` |

Untuk `rc=-2` atau `rc=-4`:

1. Mosquitto menyala, dan `MQTT_HOST` sama dengan IP laptop **saat ini**.
2. ESP32 dan laptop di jaringan yang sama. WiFi tamu atau kampus kadang memblokir koneksi antarperangkat; pakai hotspot bila perlu.
3. Windows Firewall mengizinkan port 8883 (perintahnya ada di [README backend](../../README.md)).
4. Sertifikat dibuat untuk IP laptop saat ini, dan `BROKER_CA` sama dengan `ca.crt`.

**Bila IP laptop berubah** (misalnya pindah WiFi): jalankan `bash gen-certs.sh <IP baru>` di folder `backend/mosquitto` lewat Git Bash, restart Mosquitto, ubah `MQTT_HOST`, lalu upload ulang. `ca.crt` di firmware tidak perlu diganti.

### Parkiran tetap offline di Supabase

Bila ESP32 sudah tersambung ke Mosquitto tetapi `last_seen_at` masih tanggal lama:

1. Bridge menyala, dan log-nya tidak menampilkan `[mqtt] error` atau `gagal memproses`.
2. `HOUSE_ID` di `secrets.h` sama persis dengan yang di `bridge/.env`. Bila berbeda, bridge mengabaikan datanya tanpa pesan error.

## Batasan

- Belum ada sensor kendaraan: jumlah slot tampil `-`, grafik slot tidak terisi, dan mode otomatis ditolak.
- Status pintu berasal dari perintah terakhir, bukan dari sensor posisi.
- Pintu langsung menutup setiap kali ESP32 menyala ulang.
- Jangan jalankan simulator `parking` bersamaan dengan ESP32 ini. Pakai `SIM_ONLY=safety,energy npm run simulate` (Git Bash).

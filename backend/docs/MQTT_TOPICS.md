# Kontrak Topik MQTT — Smart House 1

Satu-satunya kontrak MQTT proyek ini, untuk semua tim hardware (firmware ESP32) dan backend. Kontrak `smarthouse/<subsistem>/cmd/...` di README repo `smarthouse-iot-bridge` **tidak dipakai lagi**; cara pindahnya ada di [bagian 5](#5-pindah-dari-kontrak-smarthouse-iot-bridge). Contoh firmware lengkap: [`firmware/jemuran_lampu`](../firmware/jemuran_lampu/jemuran_lampu.ino).

Semua payload berupa **JSON UTF-8**, kecuali topik `status` yang berupa teks biasa.

`{house}` = `HOUSE_ID` (default `house1`), harus sama di firmware dan di `.env` bridge.

| Arah | Topik | QoS | Retain |
|---|---|---|---|
| ESP32 → bridge | `smarthouse/{house}/{subsystem}/telemetry` | 0 | tidak |
| ESP32 → bridge | `smarthouse/{house}/{subsystem}/status` | 1 | **ya** |
| bridge → ESP32 | `smarthouse/{house}/device/{device}/set` | 1 | tidak |
| ESP32 → bridge | `smarthouse/{house}/device/{device}/ack` | 1 | tidak |
| ESP32 → bridge | `smarthouse/{house}/device/{device}/state` | 1 | tidak |

`{subsystem}`: `parking`, `laundry_light`, `safety`, `energy`
`{device}`: `parking_gate`, `clothesline`, `house_lamp`, `safety_alarm`

**Keamanan koneksi (wajib):** sambungkan ke broker Mosquitto di laptop tim backend lewat TLS (`<IP laptop>:8883`, `WiFiClientSecure`) dengan username/password milik subsistem Anda sendiri: `esp32-parking`, `esp32-laundry-light`, `esp32-safety`, atau `esp32-energy`. Minta password, `ca.crt`, dan IP laptop ke tim backend. Broker hanya mengizinkan topik milik subsistem Anda; publish ke topik lain (termasuk `.../set`) ditolak. Jangan memakai broker publik tanpa login seperti `broker.hivemq.com`: siapa pun bisa mengirim perintah ke aktuator Anda.

---

## 1. Telemetri (tiap 2–10 detik)

Kirim hanya kunci milik subsistem Anda. Kunci yang tidak dikirim tetap memakai nilai terakhir **paling lama 60 detik** (`OFFLINE_AFTER_SECONDS`). Setelah itu dianggap sensor mati dan tampil `-`, jadi kirim setiap kunci minimal sekali per menit. Parkiran: kirim `slots_total` agar kartu menampilkan `terisi/kapasitas`; tanpa itu hanya jumlah terisi yang tampil.

| Subsistem | Contoh payload |
|---|---|
| `parking` (Imam & Wiky) | `{"slots_used": 1, "slots_total": 2}` |
| `laundry_light` (Opik & Fikhar) | `{"rain_raw": 300, "wet": false}`, opsional `temperature` & `humidity` bila memasang DHT22 |
| `safety` (Rici) | `{"gas_ppm": 175, "flame": false}` |
| `energy` (Satria) | `{"battery_pct": 85, "solar_voltage": 12.6, "charging": true}` |

Bridge memvalidasi tiap kunci. Nilai dengan tipe salah atau di luar rentang dicatat di log bridge dan nilai lama kunci itu dihapus (tampil `-`), bukan dibiarkan seolah masih terkini: `slots_used` 0–100 bulat dan ≤ `slots_total` (juga bila kapasitas dikirim di payload sebelumnya), `rain_raw` 0–4095 bulat (nilai ADC, tinggi = basah), `temperature` -20–80, `humidity` 0–100, `gas_ppm` 0–50000, `battery_pct` 0–100, `solar_voltage` 0–60, `flame`/`charging`/`wet` boolean. Kunci lain diabaikan.

Riwayat grafik disimpan sekali per menit per subsistem (`HISTORY_INTERVAL_SECONDS`): pembacaan terakhir, ditambah nilai minimum dan maksimum menit itu, supaya lonjakan singkat tetap terekam. Waktu barisnya = telemetri terakhir di menit itu, dan jendela ditulis tepat waktu walau ESP32 putus di tengahnya. Simulator menambahkan `"simulated": true`, sehingga riwayatnya tersimpan dengan `source = 'simulator'`.

Ambang peringatan (dibuat otomatis oleh database):
- `gas_ppm > 230` → notifikasi kritis dan kartu Keamanan merah; baru normal lagi saat `< 220`. Ambang disimpan di fungsi database `gas_alert_ppm()`.
- `flame: true` → notifikasi kritis
- `battery_pct < 68` → notifikasi peringatan dan kartu Energi merah; kartu baru normal lagi saat `≥ 70`

## 2. Status online (Last Will)

Saat `connect`, setel **Last Will**: topik `.../{subsystem}/status`, payload `offline`, QoS 1, retain `true`. Setelah terhubung, publish `online` (retain) ke topik yang sama.

Jika ESP32 mati/putus, broker otomatis mengirim `offline`. Sebagai cadangan, bridge juga menandai offline bila tidak ada telemetri selama 60 detik.

```cpp
// PubSubClient di atas WiFiClientSecure (TLS), port 8883
WiFiClientSecure net;
net.setCACert(BROKER_CA);        // isi certs/ca.crt dari tim backend (teks -----BEGIN CERTIFICATE-----)
PubSubClient client(net);
client.setServer("192.168.1.9", 8883);   // IP laptop broker; tanyakan bila WiFi-nya berbeda
client.connect(clientId, "esp32-safety", pass, "smarthouse/house1/safety/status", 1, true, "offline");
client.publish("smarthouse/house1/safety/status", "online", true);
```

## 3. Perintah ke aktuator

Subscribe ke `.../device/{device}/set` untuk setiap aktuator milik subsistem Anda:

```json
{ "command_id": "8f0c...", "active": true, "auto_mode": false }
```

- `active` dan `auto_mode` bersifat opsional; ubah hanya yang dikirim.
- Perintah `active` dari aplikasi selalu disertai `auto_mode: false` (pindah ke manual).

Setelah dieksekusi, **wajib** balas dalam 10 detik ke `.../device/{device}/ack` dengan `command_id` yang sama dan status aktual:

```json
{ "command_id": "8f0c...", "ok": true, "active": true, "auto_mode": false }
```

Bila gagal: `{"command_id": "8f0c...", "ok": false, "error": "Servo macet", "active": false, "auto_mode": false}`.
Tanpa ack dalam 10 detik, aplikasi menampilkan **Gagal** ("Perangkat tidak merespons").

## 4. Perubahan status di luar aplikasi

Saat aturan otomatis atau tombol fisik mengubah aktuator, publish ke `.../device/{device}/state`:

```json
{ "active": false, "auto_mode": true, "source": "auto" }
```

`source`: `auto` (dicatat di Riwayat Controlling sebagai "Otomatisasi Sistem"), `manual` (tombol fisik), atau `boot` (saat ESP32 baru menyala). Kirim `boot` sekali setelah terhubung agar aplikasi tahu status awal.

## 5. Pindah dari kontrak smarthouse-iot-bridge

Untuk firmware yang terlanjur mengikuti README `smarthouse-iot-bridge`:

| Lama | Sekarang |
|---|---|
| `smarthouse/<subsistem>/online` | `smarthouse/{house}/<subsistem>/status` (tetap `online`/`offline`, retain, Last Will) |
| `smarthouse/<subsistem>/status`: sensor | `smarthouse/{house}/<subsistem>/telemetry`, tanpa retain |
| `smarthouse/<subsistem>/status`: posisi aktuator & `auto` | `smarthouse/{house}/device/<device>/state` |
| `smarthouse/<subsistem>/cmd/<nama>` berisi `ON`/`OFF`/`IN`/`OUT` | `smarthouse/{house}/device/<device>/set` berisi JSON, **wajib** dibalas ke `.../ack` |
| `smarthouse/<subsistem>/event` | `.../state` dengan `"source": "auto"` |
| `temp`, `hum`, `solar_v` | `temperature`, `humidity`, `solar_voltage` |
| `gate`: `open`/`closed` | `active`: `true`/`false` pada `parking_gate` |
| `clothesline`: `out`/`in` | `active`: `true`/`false` pada `clothesline` |
| `lamp_tamu`, `lamp_dapur` | satu perangkat `house_lamp` (kedua lampu bersamaan) |
| `alarm` | `active` pada `safety_alarm` |
| Port 1883 tanpa login | Port 8883 TLS dengan login per subsistem |

## Menguji tanpa hardware

```bash
cd bridge
npm run simulate          # meniru 4 ESP32
mosquitto_sub -h <broker> -t 'smarthouse/house1/#' -v   # lihat semua lalu lintas
```

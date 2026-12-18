# Kontrak REST API — Smart House 1 (Mobile ↔ Backend)

> **Catatan (Desember 2026):** backend diputuskan memakai **Supabase**, bukan REST API sendiri. Aplikasi kini memakai `lib/services/supabase_smart_house_service.dart`, dan skema tabelnya ada di `backend/supabase/migrations`. Nilai `status`/`severity` dan kode subsistem & perangkat tetap sama dengan dokumen ini. Beda nama kolom: `timestamp` → `created_at`, dan `subsystem_type` → `subsystem` (tabel `notifications`).

Dokumen ini menjadi acuan bersama antara tim **Mobile (Handhika & Edsel)** dan **Backend** agar pembuatan `lib/services/api_smart_house_service.dart` langsung cocok tanpa perlu merombak UI Flutter.

- **Base URL Default**: `http://<IP_LAPTOP_SERVER>:8000/api` *(dapat diubah langsung dari menu Pengaturan di aplikasi)*
- **Header Umum**:
  ```http
  Accept: application/json
  Content-Type: application/json
  Authorization: Bearer <token>   # wajib untuk semua endpoint kecuali /login
  ```

---

## 1. Autentikasi

### `POST /login`
**Request:**
```json
{
  "email": "admin@smarthouse.id",
  "password": "password123"
}
```
**Response `200 OK`:**
```json
{
  "token": "eyJhbGciOi...",
  "user": {
    "name": "Handhika Adhitya",
    "email": "admin@smarthouse.id",
    "role": "Admin Kelompok 4"
  }
}
```

### `POST /logout`
Menghapus/mencabut token aktif. Response `200 OK` atau `204 No Content`.

---

## 2. Dashboard Monitoring (`fetchSubsystems`)

### `GET /subsystems`
Mengembalikan status terbaru 4 subsistem (`parking`, `laundry_light`, `safety`, `energy`).

**Response `200 OK`:**
```json
{
  "data": [
    {
      "type": "parking",
      "title": "Parkiran",
      "is_online": true,
      "has_alert": false,
      "metrics": [
        { "label": "Slot", "value": "1/2", "unit": "terisi" },
        { "label": "Palang", "value": "Tertutup", "unit": "" }
      ]
    },
    {
      "type": "laundry_light",
      "title": "Jemuran & Lampu",
      "is_online": true,
      "has_alert": false,
      "metrics": [
        { "label": "Suhu", "value": "28.4", "unit": "°C" },
        { "label": "Kelembapan", "value": "68", "unit": "%" },
        { "label": "Jemuran", "value": "Keluar", "unit": "" },
        { "label": "Lampu", "value": "ON", "unit": "" }
      ]
    },
    {
      "type": "safety",
      "title": "Keamanan",
      "is_online": true,
      "has_alert": false,
      "metrics": [
        { "label": "Gas", "value": "175", "unit": "ppm" },
        { "label": "Api", "value": "Tidak ada", "unit": "" },
        { "label": "Alarm", "value": "OFF", "unit": "" }
      ]
    },
    {
      "type": "energy",
      "title": "Energi",
      "is_online": true,
      "has_alert": false,
      "metrics": [
        { "label": "Baterai", "value": "85", "unit": "%" },
        { "label": "Tegangan panel", "value": "12.6", "unit": "V" },
        { "label": "Panel surya", "value": "Mengisi", "unit": "" }
      ]
    }
  ]
}
```

---

## 3. Riwayat & Grafik Historis (`fetchHistory`)

### `GET /subsystems/{type}/history?days={1|3|7|14|30}`
Contoh: `GET /subsystems/laundry_light/history?days=7`

**Response `200 OK`:**
```json
{
  "series": [
    {
      "parameter_name": "Suhu Udara",
      "unit": "°C",
      "points": [
        { "timestamp": "2026-12-12T08:00:00Z", "value": 27.5 },
        { "timestamp": "2026-12-12T10:00:00Z", "value": 29.1 }
      ]
    },
    {
      "parameter_name": "Kelembapan Udara",
      "unit": "%",
      "points": [
        { "timestamp": "2026-12-12T08:00:00Z", "value": 65.0 },
        { "timestamp": "2026-12-12T10:00:00Z", "value": 62.0 }
      ]
    }
  ]
}
```
> Statistik (*Rata-rata, Minimum, Maksimum, Jumlah Data*) sudah dihitung otomatis oleh model `SensorSeries` di Flutter.

---

## 4. Controlling & Riwayat Perintah

### `GET /devices` (`fetchControllableDevices`)
Mengembalikan daftar 4 perangkat: `parking_gate`, `clothesline`, `house_lamp`, `safety_alarm`.

### `POST /devices/{deviceId}/command` (`sendDeviceCommand`)
**Request:**
```json
{
  "target_active": true,
  "target_auto_mode": false
}
```
*(Kirim field yang ingin diubah saja; jika `target_active` dikirim, perangkat berpindah ke mode manual).*

### `GET /control-logs` (`fetchControlLogs`)
**Response `200 OK`:**
```json
{
  "data": [
    {
      "id": "log-101",
      "device_name": "Palang Parkir",
      "command_label": "Buka Palang",
      "timestamp": "2026-12-12T10:15:00Z",
      "status": "success",
      "actor": "Mobile App"
    }
  ]
}
```
Nilai `status`: `"sending"`, `"success"`, atau `"failed"`.

---

## 5. Notifikasi & Peringatan

### `GET /notifications` (`fetchNotifications`)
**Response `200 OK`:**
```json
{
  "data": [
    {
      "id": "notif-201",
      "title": "Peringatan Kadar Gas Tinggi!",
      "message": "Sensor keamanan membaca kadar gas 242 ppm.",
      "subsystem_type": "safety",
      "severity": "critical",
      "timestamp": "2026-12-12T10:20:00Z",
      "is_read": false
    }
  ]
}
```
Nilai `severity`: `"critical"`, `"warning"`, atau `"info"`.

### `PATCH /notifications/{id}/read` (`markNotificationRead`)
Menandai satu notifikasi sudah dibaca.

### `PATCH /notifications/read-all` (`markAllNotificationsRead`)
Menandai seluruh notifikasi sudah dibaca.

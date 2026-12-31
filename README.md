# Smart House 1 — Aplikasi Mobile (Kelompok 4)

Aplikasi mobile pendamping proyek akhir **Praktikum Pemrograman IoT — Smart House 1** (Program Studi Informatika, Institut Teknologi Nasional Bandung, TA 2026/2027).

Dibangun menggunakan **Flutter (Dart)** untuk Android (dan dapat dijalankan di Chrome saat pengembangan UI) dengan arsitektur berlapis agar bersih, terstruktur, dan mudah dilanjutkan bersama.

---

## Tim Pengembang Mobile
- **Handhika Adhitya Pranata** (152024165) — *Setup proyek, arsitektur aplikasi, seluruh UI/UX, simulasi data (Mock Service), state management, dan pengujian widget.*
- **Edsel Sulthan Farrel** (152024166) — *Lanjutan pengembangan (integrasi REST API Backend, notifikasi lokal/push Android, penyimpanan sesi/pengaturan lokal, uji integrasi hardware, dan build APK release).*

### Pembagian Subsistem Hardware (Kelompok 4)
| Subsistem | PIC Hardware | Parameter & Aktuator |
| :--- | :--- | :--- |
| **Parkiran** | Imam & Wiky | Status slot parkir, palang parkir (Servo 1) |
| **Jemuran & Lampu** | Opik & Fikhar | Sensor hujan, jemuran otomatis (Servo 2), LED lampu |
| **Keamanan (Gas & Api)** | Rici | Kadar gas (ppm), deteksi api, alarm/sirine darurat |
| **Energi (Panel Surya)** | Satria | Kapasitas baterai (%), tegangan panel surya (V), status pengisian |

---

## Ringkasan Progres (Yang Sudah Dikerjakan oleh Handhika)

Seluruh kerangka arsitektur dan tampilan antarmuka (**Tahap 0–4**) sudah selesai dan lulus `flutter analyze` serta `flutter test`:

1. **Setup Proyek & Sistem Desain (`lib/core/theme/app_theme.dart`)**
   - Proyek Flutter Android + Web dengan library `provider`, `dio`, dan `fl_chart`.
   - Sistem tema khusus (hijau daun di atas kanvas putih kehijauan, kartu putih membulat, foto header, font Figtree, *tabular figures*) yang mendukung **Mode Terang** dan **Mode Gelap**.
2. **Halaman Login (`lib/screens/auth/login_screen.dart`)**
   - Validasi form email & password, tombol tampilkan/sembunyikan password, *loading state*, serta tombol ubah **Alamat Server API** sebelum login.
   - Akun demo (mode simulasi): `admin@smarthouse.id` / `123456`.
3. **Dashboard Utama (`lib/screens/dashboard/dashboard_screen.dart`)**
   - Header foto berisi sapaan dan tombol notifikasi, lalu kartu kondisi rumah (status normal/waspada, jam *update* otomatis tiap 5 detik, jumlah subsistem online).
   - 4 kotak metrik utama (misal Suhu, Kelembapan, Gas, Baterai) dengan garis kecil dari pembacaan terakhir.
   - *AlertBanner* otomatis saat ada subsistem dalam kondisi bahaya.
   - 4 kartu subsistem (Parkiran, Jemuran & Lampu, Keamanan, Energi) dengan kotak metrik 2 kolom yang tersinkronisasi dengan tab Kontrol.
4. **Halaman Detail Subsistem & Grafik Historis (`lib/screens/subsystem_detail/subsystem_detail_screen.dart`)**
   - Header foto dengan metrik terkini, *gauge* pengukuran terakhir (hanya baca), kondisi *live* terbaru + **Filter Periode Wajib Modul: `1 Hari`, `3 Hari`, `7 Hari`, `14 Hari`, `30 Hari`**.
   - Grafik garis interaktif menggunakan `fl_chart` lengkap dengan *tooltip* sentuh dan pilihan multi-parameter (misal Suhu vs Kelembapan, Baterai vs Tegangan Surya).
   - Grid statistik 2×2 wajib modul (**Rata-rata, Minimum, Maksimum, Jumlah Data**, dan waktu pembaruan terakhir) + 5 riwayat pengukuran terakhir.
5. **Halaman Kontrol & Otomatisasi (`lib/screens/control/control_screen.dart`)**
   - Kontrol 4 aktuator: **Palang Parkir**, **Jemuran Pakaian**, **Lampu LED Rumah**, dan **Alarm Darurat**.
   - Grid perangkat berfoto dengan tombol daya dan filter per subsistem. Ketuk kartu untuk membuka panel berisi sakelar **Mode Otomatis / Manual**, aturan otomatisasi, dan tombol aksi.
   - **Dialog Konfirmasi Keselamatan** untuk perangkat sensitif (Palang Parkir & Alarm Darurat).
   - **Riwayat Controlling** dengan alur status eksekusi `Mengirim` → `Berhasil` / `Gagal`, langsung menyinkronkan status kartu di Dashboard.
6. **Tab Notifikasi & Mode Senyap (`lib/screens/notifications/notifications_screen.dart`)**
   - Peringatan otomatis (dengan *cooldown* 30 detik anti-spam) untuk gas tinggi, baterai rendah, subsistem offline, dan sirine aktif.
   - *Badge* angka merah *live* di bilah navigasi bawah, filter **Semua / Belum Dibaca**, tombol **Dibaca Semua**, dan klik notifikasi langsung membuka halaman Detail Subsistem terkait.
   - **Sakelar ON/OFF Notifikasi** (sinkron antara tab Notifikasi & Pengaturan) untuk mematikan *polling* dan menyembunyikan *badge* merah agar tidak mengganggu.
7. **Tab Pengaturan (`lib/screens/settings/settings_screen.dart`)**
   - Profil akun aktif, pengaturan **Alamat Server API** (mudah diganti saat demo di lab tanpa *build* ulang APK), sakelar **Mode Gelap**, sakelar **Peringatan Notifikasi**, info proyek, dan **Logout** dengan konfirmasi.
8. **Pengujian Otomatis (`test/widget_test.dart`)**
   - Widget test *end-to-end* yang menguji Login → Dashboard → Kontrol → Notifikasi (termasuk ON/OFF) → Pengaturan → Logout.

---

## Tugas Lanjutan (Untuk Edsel / Kolaborasi Berikutnya)

- [x] **Integrasi Backend Supabase**: `lib/services/supabase_smart_house_service.dart` mengimplementasikan `SmartHouseService` di atas Supabase. Data sensor masuk lewat MQTT → bridge → Supabase (folder `backend/`). Aktif otomatis bila kredensial diberikan saat `flutter run` (lihat langkah 3).
- [x] **Uji Backend Asli**: Migrasi sudah terpasang di project Supabase. Bridge + simulator (`npm start` & `npm run simulate` di `backend/bridge`) lulus uji alur lengkap: telemetri 4 subsistem masuk, perintah Lampu `Mengirim` → `Berhasil` (±2 detik), riwayat controlling & grafik (`get_history`) terisi, notifikasi gas tinggi muncul, dan saat simulator dimatikan keempat subsistem *offline* + notifikasinya muncul.
- [x] **Penyimpanan Lokal Persisten**: Mode gelap, preferensi notifikasi, dan alamat server API disimpan dengan `shared_preferences` (`SettingsProvider`). Sesi login (token) disimpan oleh `supabase_flutter` dan dipulihkan saat aplikasi dibuka (`AuthProvider.isRestoring`), jadi tidak perlu login ulang.
- [x] **Notifikasi Sistem Android**: `flutter_local_notifications` menampilkan peringatan baru (kritis/peringatan: gas, api, baterai, subsistem offline) di *status bar* lewat `LocalAlertNotifier`, mengikuti sakelar notifikasi. Batasan: peringatan dicek dengan *polling* tiap 5 detik selama aplikasi masih hidup (termasuk di latar belakang); bila aplikasi ditutup paksa, perlu FCM (opsional, belum dipasang).
- [ ] **Uji di Perangkat Android Asli**: Tes koneksi ke Supabase dari HP (izin internet sudah ditambahkan di `AndroidManifest.xml`).
- [ ] **Uji Integrasi dengan Hardware ESP32**: Dokumentasikan bukti (screenshot/video) perintah dari aplikasi menggerakkan palang, jemuran, lampu, dan sirine.
- [ ] **Build APK Release**: Bangun `app-release.apk` untuk dikumpulkan.

---

## Struktur Folder (Arsitektur Anti-Spaghetti)

```text
lib/
├─ main.dart                        # Entry point: inisialisasi Supabase, penyimpanan lokal, notifikasi
├─ app.dart                         # MultiProvider, tema, dan auth gate (Login <-> HomeShell)
├─ core/
│   ├─ config/supabase_config.dart  # Kredensial Supabase dari --dart-define
│   └─ theme/
│       ├─ app_theme.dart           # Sistem desain: warna, tipografi, tema terang & gelap
│       └─ app_images.dart          # Foto per subsistem & perangkat (assets/images/)
├─ models/                          # Cetakan data immutable (DTO)
│   ├─ auth_session.dart
│   ├─ subsystem_status.dart
│   ├─ sensor_history.dart
│   ├─ device_control.dart
│   └─ app_notification.dart
├─ services/                        # Lapisan sumber data
│   ├─ smart_house_service.dart     # Kontrak/interface utama (JANGAN dipecah ke UI)
│   ├─ mock_smart_house_service.dart# Data simulasi (dipakai bila Supabase belum diatur)
│   ├─ supabase_smart_house_service.dart # Data asli dari Supabase
│   ├─ alert_notifier.dart          # Kontrak notifikasi status bar (+ versi kosong untuk tes/web)
│   └─ local_alert_notifier.dart    # Notifikasi status bar Android (flutter_local_notifications)
├─ providers/                       # State management (ChangeNotifier)
│   ├─ auth_provider.dart
│   ├─ settings_provider.dart
│   ├─ dashboard_provider.dart
│   ├─ subsystem_detail_provider.dart
│   ├─ control_provider.dart
│   └─ notification_provider.dart
├─ screens/                         # Halaman utama per fitur
│   ├─ auth/login_screen.dart
│   ├─ home/home_shell.dart         # Bottom NavigationBar (4 tab)
│   ├─ dashboard/dashboard_screen.dart
│   ├─ subsystem_detail/subsystem_detail_screen.dart
│   ├─ control/control_screen.dart
│   ├─ notifications/notifications_screen.dart
│   └─ settings/settings_screen.dart
└─ widgets/                         # Komponen UI kecil yang dapat dipakai ulang
    ├─ status_chip.dart
    ├─ alert_banner.dart
    ├─ subsystem_card.dart
    ├─ history_line_chart.dart
    ├─ stats_summary_grid.dart
    ├─ device_control_card.dart     # Isi panel bawah di tab Kontrol
    ├─ device_tile.dart             # Kartu foto + tombol daya di grid Kontrol
    ├─ metric_tile.dart
    ├─ photo_header.dart
    ├─ reading_gauge.dart
    ├─ two_column_grid.dart
    ├─ control_log_tile.dart
    └─ notification_tile.dart
```

> **Prinsip Utama:** Layar (`screens/`) dan komponen (`widgets/`) **tidak boleh** memanggil HTTP/Dio secara langsung. Semua akses data wajib melewati `SmartHouseService` → `Provider` → `Screen`.

---

## Cara Menjalankan di Laptop Teman (Panduan untuk Edsel)

### 1. Prasyarat
Pastikan sudah terpasang di laptop:
- **Git**
- **Flutter SDK** (disarankan versi stable terbaru, proyek dibuat di Flutter `3.47+` / Dart `^3.13`)
- **Android Studio** + Android SDK (untuk menjalankan di Emulator / HP Android & build APK)
- **VS Code** (dengan ekstensi *Flutter* dan *Dart*) atau Android Studio

Cek kesiapan dengan menjalankan:
```bash
flutter doctor
```
Pastikan bagian **Flutter**, **Android toolchain**, dan **Chrome** bertanda `[√]`.

### 2. Clone Repository & Pasang Dependensi
```bash
git clone <URL_REPOSITORY_GITHUB_KALIAN>
cd smart_house_app
flutter pub get
```

### 3. Menjalankan Aplikasi
Tanpa pengaturan apa pun, aplikasi memakai **data dummy (Mock)**. Untuk memakai data asli dari Supabase:

1. Salin `supabase.env.example.json` menjadi `supabase.env.json` (file ini tidak ikut ter-commit).
2. Isi `SUPABASE_URL` dan `SUPABASE_PUBLISHABLE_KEY` dari Supabase Dashboard → *Project Settings → API Keys* (anon key lama juga bisa).
3. Tambahkan `--dart-define-from-file=supabase.env.json` ke perintah `flutter run` / `flutter build` di bawah.
4. Login memakai akun yang dibuat di Supabase Dashboard → *Authentication → Users*.

**Opsi A — Di Chrome (paling cepat untuk cek UI):**
```bash
flutter run -d chrome
```

**Opsi B — Di HP Android Asli (disarankan saat integrasi API & notifikasi):**
1. Aktifkan **Developer Options** & **USB Debugging** di HP Android.
2. Colokkan kabel USB ke laptop, lalu pilih *Allow USB Debugging* di layar HP.
3. Cek apakah HP terdeteksi, lalu jalankan:
   ```bash
   flutter devices
   flutter run
   ```

**Opsi C — Di Android Emulator:**
1. Buka Android Studio → **Device Manager** → nyalakan salah satu emulator Android.
2. Jalankan `flutter run`.

### 4. Aturan Kolaborasi Git (Wajib Pakai Branch!)
> **DILARANG `git push` langsung ke branch `main`!**
> Branch `main` dijaga tetap stabil dan siap demo. Setiap penambahan fitur atau perbaikan bug **wajib** dikerjakan di branch terpisah, lalu digabung lewat **Pull Request (PR)** di GitHub.

Alur kerja harian yang wajib diikuti:
```bash
# 1. Pastikan branch main selalu terbaru
git checkout main
git pull origin main

# 2. Buat branch baru sesuai fitur (contoh untuk Edsel)
git checkout -b feat/edsel-api-integration

# 3. Kerjakan kode, lalu pastikan lolos analisis & tes
flutter analyze
flutter test

# 4. Commit dan push ke branch sendiri (BUKAN ke main)
git add .
git commit -m "feat: integrasi endpoint login dan dashboard API"
git push -u origin feat/edsel-api-integration
```
5. Buka GitHub → klik **Compare & pull request** → buat **Pull Request** ke branch `main` agar bisa di-*review* bersama sebelum di-*merge*.

Contoh penamaan branch:
- `feat/edsel-api-integration` (fitur baru)
- `feat/edsel-android-notifications` (fitur notifikasi Android)
- `fix/dashboard-overflow` (perbaikan bug)

### 5. Verifikasi Kode & Build APK
Jalankan selalu sebelum *commit* atau *push*:
```bash
flutter analyze
flutter test
```
Untuk membuat file APK Android yang siap diinstal di HP:
```bash
flutter build apk --release --dart-define-from-file=supabase.env.json
```
Hasil APK tersimpan di `build/app/outputs/flutter-apk/app-release.apk`.

### 6. Troubleshooting Umum
- **Perubahan tidak muncul setelah `git pull`**: jalankan `flutter pub get`, lalu lakukan **Hot Restart** (tekan `R` besar di terminal, bukan `r` kecil).
- **Error Gradle saat pertama kali run di Android**: pastikan koneksi internet aktif karena Gradle perlu mengunduh dependensi Android pertama kali, atau jalankan `flutter clean && flutter pub get`.
- **Aplikasi masih menampilkan data dummy**: pastikan `--dart-define-from-file=supabase.env.json` ikut dijalankan dan kedua nilai di file itu terisi. Lakukan *Hot Restart* penuh (stop lalu `flutter run` lagi), karena nilai `--dart-define` hanya terbaca saat build.
- **Perintah kontrol selalu "Gagal"**: bridge MQTT belum berjalan atau ESP32/simulator tidak membalas ack dalam 10 detik. Cek log bridge di `backend/bridge`.
- **`JAVA_HOME is set to an invalid directory ... Android Studio\jbr`**: Flutter masih menunjuk JDK Android Studio yang sudah tidak ada. Arahkan ke JDK yang terpasang, mis. `flutter config --jdk-dir="C:\Program Files\Java\jdk-17"`.
- **Notifikasi tidak muncul di status bar**: pastikan izin notifikasi aplikasi diizinkan (Android 13+ menanyakannya saat aplikasi pertama dibuka) dan sakelar *Peringatan notifikasi* di Pengaturan menyala.

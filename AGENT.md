# AGENT.md — Panduan Pengembangan Smart House 1 (Mobile)

File ini berisi aturan arsitektur, konvensi kode, dan konteks proyek agar setiap pengembang (Handhika, Edsel) maupun AI coding assistant dapat melanjutkan kode tanpa merusak struktur yang sudah rapi.

---

## 1. Konteks Proyek
- **Nama Proyek**: Smart House 1 — Aplikasi Mobile (Kelompok 4, Praktikum Pemrograman IoT, Informatika ITENAS TA 2026/2027).
- **Target Platform**: Android (APK release untuk pengumpulan). Web/Chrome hanya untuk mempercepat pengembangan UI.
- **Tech Stack**: Flutter (Dart), `provider` (state management), `supabase_flutter` (backend: auth, database), `fl_chart` (grafik historis), `shared_preferences` (pengaturan lokal), `flutter_local_notifications` (notifikasi status bar Android).
- **Backend**: ESP32 → MQTT (Mosquitto di laptop, TLS + ACL per perangkat) → bridge Node.js → Supabase ← aplikasi mobile & website. Skema database, bridge, dan kontrak topik MQTT ada di folder `backend/` repo ini (lihat `backend/README.md`).
- **4 Subsistem Hardware**:
  1. `SubsystemType.parking` — Parkiran (Imam & Wiky): slot parkir, palang parkir (Servo 1).
  2. `SubsystemType.laundryLight` — Jemuran & Lampu (Opik & Fikhar): sensor hujan, jemuran (Servo 2), LED lampu.
  3. `SubsystemType.safety` — Keamanan (Rici): kadar gas (ppm), deteksi api, alarm/sirine darurat.
  4. `SubsystemType.energy` — Energi (Satria): baterai (%), tegangan panel surya (V), status pengisian.

---

## 2. Arsitektur & Aturan Anti-Spaghetti Code

Alur data **wajib satu arah**:
```text
SmartHouseService (data) -> Provider (state & logika) -> Screen & Widget (UI murni)
```

### Aturan Wajib
1. **Jangan panggil `Supabase` / HTTP di `screens/` atau `widgets/`**. Semua komunikasi jaringan wajib berada di dalam implementasi `SmartHouseService` (`lib/services/`).
2. **Jangan ubah UI atau Provider saat mengganti sumber data**:
   - `lib/services/supabase_smart_house_service.dart` adalah implementasi asli; `mock_smart_house_service.dart` dipakai bila kredensial Supabase tidak diberikan (juga oleh `flutter test`).
   - Pemilihan service hanya di **satu tempat**, yaitu `lib/app.dart` (`Provider<SmartHouseService>`), berdasarkan `SupabaseConfig.isConfigured`.
   - Kredensial dibaca dari `--dart-define-from-file=supabase.env.json`; jangan menulis URL/key di kode.
3. **Pertahankan pemisahan widget**: jika sebuah komponen UI dipakai ulang atau melebihi ~80 baris, pecah ke `lib/widgets/` atau private widget class yang rapi.
4. **Semua model di `lib/models/` harus immutable (`final`)** dengan `copyWith(...)` bila perlu diperbarui.
5. **Gerak/animasi**: ambil durasi & kurva dari `context.motion` (`lib/core/theme/app_motion.dart`), jangan hardcode `Duration`. Pakai widget di `lib/widgets/motion_widgets.dart` (`StateSwitcher`, `ValueChange`, `RevealIf`, `LoadingSkeleton`, `AmbientPulse`). Status perangkat di UI hanya berubah dari jawaban perangkat (ack), tidak pernah dari tombol yang ditekan.
6. **Konsistensi Tema Terang & Gelap**: gunakan warna/border dari `AppTheme` (`AppTheme.cardBorder(context)`, `AppTheme.subtleFill(context)`) atau `Theme.of(context).colorScheme`. Hindari hardcode `Colors.white` / `Colors.black` pada permukaan kartu. Teks di atas foto wajib lewat `PhotoHeader` (lapisan kanvas menjaga kontras).
7. **Foto**: ambil dari `app_images.dart`; foto baru harus berlisensi bebas dan dicatat di `assets/images/CREDITS.md`.

---

## 3. Konvensi Keamanan Async & Hot Reload
- Di semua `ChangeNotifier` (`lib/providers/`):
  - Gunakan `bool? _disposed;` dan cek `if (_disposed == true) return;` setiap kali selesai `await` sebelum memanggil `notifyListeners()`.
  - Wajib batalkan `Timer` di dalam `dispose()`.
- Di semua `Screen` / `Widget`:
  - Selalu cek `if (!context.mounted) return;` setelah `await` sebelum memakai `BuildContext` (`Navigator`, `ScaffoldMessenger`, `context.read`).
- Di `HomeShell` atau widget induk, gunakan `context.select` untuk data kecil (seperti `unreadCount` atau `alertsEnabled`) agar tidak memicu *rebuild* yang tidak perlu.

---

## 4. Prioritas Pekerjaan Berikutnya
1. ~~Uji Supabase asli~~ (selesai): migrasi terpasang; bridge + simulator lulus uji Dashboard, Kontrol (ack), Notifikasi, dan status offline.
2. ~~Persistensi Lokal~~ (selesai): `SettingsProvider` menerima `SharedPreferences` (dari `main.dart`); tanpa itu (tes) hanya di memori. Sesi login dipulihkan lewat `SmartHouseService.restoreSession()` saat `AuthProvider` dibuat. Menu "Alamat Server API" tidak dipakai oleh backend Supabase.
3. ~~Notifikasi Android~~ (selesai): `NotificationProvider` meneruskan peringatan baru ke `AlertNotifier` (`LocalAlertNotifier` di Android, `NoopAlertNotifier` di tes/web). Opsional berikutnya: FCM agar tetap muncul saat aplikasi ditutup paksa.
4. **Pengujian Android**: uji di HP asli (koneksi Supabase, izin notifikasi), uji dengan ESP32, lalu terakhir `flutter build apk --release --dart-define-from-file=supabase.env.json`.

---

## 5. Verifikasi Wajib Sebelum Commit / Push
Setiap selesai mengubah kode, **wajib** menjalankan kedua perintah ini dan memastikan hasilnya bersih:
```bash
flutter analyze
flutter test
```
Jangan menghapus atau merusak alur pengujian *end-to-end* di `test/widget_test.dart`; perbarui tes jika alur atau label UI sengaja diubah.

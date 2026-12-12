# AGENT.md — Panduan Pengembangan Smart House 1 (Mobile)

File ini berisi aturan arsitektur, konvensi kode, dan konteks proyek agar setiap pengembang (Handhika, Edsel) maupun AI coding assistant dapat melanjutkan kode tanpa merusak struktur yang sudah rapi.

---

## 1. Konteks Proyek
- **Nama Proyek**: Smart House 1 — Aplikasi Mobile (Kelompok 4, Praktikum Pemrograman IoT, Informatika ITENAS TA 2026/2027).
- **Target Platform**: Android (APK release untuk pengumpulan). Web/Chrome hanya untuk mempercepat pengembangan UI.
- **Tech Stack**: Flutter (Dart), `provider` (state management), `dio` (HTTP client), `fl_chart` (grafik historis).
- **4 Subsistem Hardware**:
  1. `SubsystemType.parking` — Parkiran (Imam & Wiky): slot parkir, palang parkir (Servo 1).
  2. `SubsystemType.laundryLight` — Jemuran & Lampu (Opik & Fikhar): suhu & kelembapan (DHT22), jemuran (Servo 2), LED lampu.
  3. `SubsystemType.safety` — Keamanan (Rici): kadar gas (ppm), deteksi api, alarm/sirine darurat.
  4. `SubsystemType.energy` — Energi (Satria): baterai (%), tegangan panel surya (V), status pengisian.

---

## 2. Arsitektur & Aturan Anti-Spaghetti Code

Alur data **wajib satu arah**:
```text
SmartHouseService (data) -> Provider (state & logika) -> Screen & Widget (UI murni)
```

### Aturan Wajib
1. **Jangan panggil `Dio` / HTTP di `screens/` atau `widgets/`**. Semua komunikasi jaringan wajib berada di dalam implementasi `SmartHouseService` (`lib/services/`).
2. **Jangan ubah UI atau Provider saat berpindah dari Mock ke Backend**:
   - Buat file baru `lib/services/api_smart_house_service.dart` yang mengimplementasikan `SmartHouseService` (mengacu ke `docs/API_CONTRACT.md`).
   - Ganti penyedia service di **satu tempat saja**, yaitu `lib/app.dart` (`Provider<SmartHouseService>`).
3. **Pertahankan pemisahan widget**: jika sebuah komponen UI dipakai ulang atau melebihi ~80 baris, pecah ke `lib/widgets/` atau private widget class yang rapi.
4. **Semua model di `lib/models/` harus immutable (`final`)** dengan `copyWith(...)` bila perlu diperbarui.
5. **Konsistensi Tema Terang & Gelap**: gunakan warna/border dari `AppTheme` (`AppTheme.cardBorder(context)`, `AppTheme.subtleFill(context)`) atau `Theme.of(context).colorScheme`. Hindari hardcode `Colors.white` / `Colors.black` pada permukaan kartu.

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
1. **Backend REST API (`ApiSmartHouseService`)**: implementasi seluruh method pada `lib/services/smart_house_service.dart` menggunakan `dio` dengan `baseUrl` dinamis dari `SettingsProvider.serverBaseUrl` dan header `Authorization: Bearer <token>`.
2. **Persistensi Lokal**: tambahkan `shared_preferences` dan/atau `flutter_secure_storage` untuk menyimpan token login, `serverBaseUrl`, `themeMode`, dan `alertsEnabled`.
3. **Notifikasi Android**: tambahkan `flutter_local_notifications` (dan opsional FCM) dengan tetap menghormati status `SettingsProvider.alertsEnabled`.
4. **Pengujian Android**: pastikan `android/app/src/main/AndroidManifest.xml` memiliki `<uses-permission android:name="android.permission.INTERNET"/>` dan uji `flutter build apk --release`.

---

## 5. Verifikasi Wajib Sebelum Commit / Push
Setiap selesai mengubah kode, **wajib** menjalankan kedua perintah ini dan memastikan hasilnya bersih:
```bash
flutter analyze
flutter test
```
Jangan menghapus atau merusak alur pengujian *end-to-end* di `test/widget_test.dart`; perbarui tes jika alur atau label UI sengaja diubah.

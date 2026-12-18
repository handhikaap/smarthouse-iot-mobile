import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_house_app/app.dart';

void main() {
  testWidgets('Alur Login, Dashboard, Kontrol, Notifikasi, dan Pengaturan', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const SmartHouseApp());
    await tester.pump();

    // 1. Awalnya tampil halaman Login.
    expect(find.text('Masuk'), findsOneWidget);
    await tester.tap(find.text('Masuk'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600)); // proses login selesai
    await tester.pump(const Duration(milliseconds: 700)); // dashboard termuat

    // 2. Pastikan 4 subsistem tampil di Dashboard (kartu + lampu panel rumah).
    expect(find.text('Parkiran'), findsOneWidget);
    expect(find.text('Jemuran & Lampu'), findsOneWidget);
    expect(find.text('Keamanan'), findsNWidgets(2));
    expect(find.text('Energi'), findsNWidgets(2));
    expect(find.text('Parkir'), findsOneWidget);

    // 3. Pindah ke tab Kontrol dan jalankan perintah manual.
    await tester.tap(find.text('Kontrol'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Lampu LED Rumah'), findsOneWidget);
    await tester.tap(find.text('Matikan'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Lampu LED Rumah · Matikan'), findsOneWidget);

    // 4. Pindah ke tab Notifikasi, tandai dibaca, lalu uji sakelar ON/OFF.
    await tester.tap(find.text('Notifikasi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Notifikasi aktif'), findsOneWidget);
    expect(find.text('Tandai dibaca'), findsOneWidget);
    await tester.tap(find.text('Tandai dibaca'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Belum dibaca · 0'), findsOneWidget);

    await tester.tap(find.text('Notifikasi aktif'));
    await tester.pump();
    expect(find.text('Notifikasi mati'), findsOneWidget);
    await tester.tap(find.text('Notifikasi mati'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Notifikasi aktif'), findsOneWidget);

    // 5. Pindah ke tab Pengaturan, cek profil & uji Logout.
    await tester.tap(find.text('Pengaturan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Handhika Adhitya'), findsOneWidget);
    expect(find.text('Tema'), findsOneWidget);
    expect(find.text('Sistem'), findsOneWidget);
    expect(find.text('Alamat server API'), findsOneWidget);

    await tester.tap(find.text('Keluar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Keluar dari akun?'), findsOneWidget);
    await tester.tap(find.text('Keluar').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Kembali ke halaman Login.
    expect(find.text('Masuk'), findsOneWidget);

    // Lepas widget lebih dulu agar timer berkala berhenti, lalu selesaikan sisa Future.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_house_app/app.dart';
import 'package:smart_house_app/core/theme/app_theme.dart';
import 'package:smart_house_app/models/app_notification.dart';
import 'package:smart_house_app/models/sensor_history.dart';
import 'package:smart_house_app/models/subsystem_status.dart';
import 'package:smart_house_app/widgets/history_line_chart.dart';
import 'package:smart_house_app/widgets/notification_tile.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('Kontras teks WCAG AA (4.5:1)', () {
    for (final (name, theme) in [
      ('terang', AppTheme.light),
      ('gelap', AppTheme.dark),
    ]) {
      test('tema $name', () {
        final c = theme.extension<HouseColors>()!;
        final texts = {
          'negative': c.negative,
          'textSecondary': c.textSecondary,
          'textMuted': c.textMuted,
          'accent': c.accent,
        };
        final backgrounds = {
          'canvas': c.canvas,
          'surface': c.surface,
          // Latar AlertBanner dan pesan galat login.
          'tint bahaya': Color.alphaBlend(
            c.negative.withValues(alpha: 0.08),
            c.canvas,
          ),
        };
        for (final t in texts.entries) {
          for (final b in backgrounds.entries) {
            if (b.key == 'tint bahaya' && t.key != 'negative') continue;
            expect(
              _contrast(t.value, b.value),
              greaterThanOrEqualTo(4.5),
              reason: '${t.key} di atas ${b.key}',
            );
          }
        }
        expect(
          _contrast(c.onAccent, c.accent),
          greaterThanOrEqualTo(4.5),
          reason: 'teks chip terpilih di atas hijau',
        );
        expect(
          _contrast(c.onNegative, c.negative),
          greaterThanOrEqualTo(4.5),
          reason: 'angka badge di atas merah',
        );
      });
    }
  });

  testWidgets('Notifikasi menulis tingkat keparahan, bukan hanya warna', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: NotificationTile(
            notification: AppNotification(
              id: 'n1',
              title: 'Kebocoran Gas',
              message: 'Gas 320 ppm',
              subsystemType: SubsystemType.safety,
              severity: NotificationSeverity.critical,
              timestamp: DateTime(2026, 12, 18, 17, 25),
            ),
            onTap: () {},
          ),
        ),
      ),
    );
    expect(find.textContaining('Kritis'), findsOneWidget);
  });

  testWidgets('Grafik punya ringkasan untuk pembaca layar', (tester) async {
    final handle = tester.ensureSemantics();
    final t0 = DateTime(2026, 12, 18, 10);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: HistoryLineChart(
            series: SensorSeries(
              parameterName: 'Suhu Udara',
              unit: '°C',
              points: [
                HistoryPoint(timestamp: t0, value: 26.5),
                HistoryPoint(
                  timestamp: t0.add(const Duration(minutes: 24)),
                  value: 29.1,
                ),
              ],
            ),
            period: HistoryPeriod.day1,
            color: Colors.green,
          ),
        ),
      ),
    );
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'Grafik Suhu Udara, 2 titik, terendah 26\.5 °C, '
          r'tertinggi 29\.1 °C, terakhir 29\.1 °C',
        ),
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('Teks 200% di HP kecil: tidak ada layout yang meluap', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    // Simpan detail galat (berisi widget penyebab & barisnya), bukan hanya pesannya.
    final errors = <FlutterErrorDetails>[];
    final originalOnError = FlutterError.onError;
    FlutterError.onError = errors.add;
    // Catat dulu, laporkan di akhir: handler harus dikembalikan sebelum
    // expect gagal, kalau tidak runner tes macet.
    final failures = <String>[];
    void noOverflow(String where) {
      if (errors.isEmpty) return;
      failures.add('$where:\n${errors.map((e) => e.toString()).join('\n')}');
      errors.clear();
    }

    // Gulir sampai bawah agar semua item daftar ikut dibangun dan diukur.
    Future<void> scrollThrough(String where) async {
      for (var i = 0; i < 12; i++) {
        await tester.dragFrom(const Offset(180, 450), const Offset(0, -300));
        await tester.pump(const Duration(milliseconds: 300));
        noOverflow('$where (gulir ${i + 1})');
      }
    }

    try {
      await tester.pumpWidget(const SmartHouseApp());
      await tester.pump();
      noOverflow('Login');

      // Header foto + teks 200%: tombolnya perlu digulir dulu.
      await tester.ensureVisible(find.text('Masuk'));
      await tester.pump();
      await tester.tap(find.text('Masuk'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 300));
      noOverflow('Dashboard');
      await tester.scrollUntilVisible(
        find.text('Parkiran'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Parkiran').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      noOverflow('Detail subsistem');
      await scrollThrough('Detail subsistem');
      await tester.pageBack();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await scrollThrough('Dashboard');

      for (final tab in ['Kontrol', 'Notifikasi', 'Pengaturan']) {
        await tester.tap(find.widgetWithText(NavigationDestination, tab));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        noOverflow(tab);
        await scrollThrough(tab);
      }

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    } finally {
      FlutterError.onError = originalOnError;
    }
    expect(failures, isEmpty, reason: failures.join('\n\n'));
  });
}

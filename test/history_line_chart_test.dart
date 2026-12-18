import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_house_app/core/theme/app_theme.dart';
import 'package:smart_house_app/models/sensor_history.dart';
import 'package:smart_house_app/widgets/history_line_chart.dart';

void main() {
  // Pola data nyata: dua bucket malam, bridge mati ±13 jam, lalu data pagi.
  final day = DateTime(2026, 12, 13);
  final points = [
    for (final m in [19 * 60 + 24, 21 * 60 + 24])
      HistoryPoint(timestamp: day.add(Duration(minutes: m)), value: 1),
    for (var m = 34 * 60 + 48; m <= 35 * 60 + 48; m += 24)
      HistoryPoint(timestamp: day.add(Duration(minutes: m)), value: 1.3),
  ];
  final now = day.add(const Duration(hours: 36));

  testWidgets('jeda data memutus garis dan label sumbu di jam bulat', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: HistoryLineChart(
              series: SensorSeries(
                parameterName: 'Slot',
                unit: 'mobil',
                points: points,
              ),
              period: HistoryPeriod.day1,
              color: Colors.green,
              now: now,
            ),
          ),
        ),
      ),
    );

    final spots = tester
        .widget<LineChart>(find.byType(LineChart))
        .data
        .lineBarsData
        .single
        .spots;
    // 19:24 dan 21:24 berjarak 2 jam (> 2 bucket 24 menit) → putus juga;
    // lalu jeda malam → putus. Data pagi (tiap 24 menit) tetap menyambung.
    expect(spots.where((s) => s.isNull()).length, 2);
    expect(spots.where((s) => !s.isNull()).length, points.length);

    final labels = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .where((s) => RegExp(r'^\d\d[:/]\d\d$').hasMatch(s))
        .toList();
    expect(labels, isNotEmpty);
    // Semua label berupa jam bulat, termasuk tengah malam ("00:00").
    expect(labels, contains('00:00'));
    for (final l in labels) {
      expect(l, matches(RegExp(r'^\d\d:00$')));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('sumbu X selebar periode, label tanggal untuk 7 hari', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: HistoryLineChart(
              series: SensorSeries(
                parameterName: 'Kadar Gas',
                unit: 'ppm',
                points: points,
              ),
              period: HistoryPeriod.day7,
              color: Colors.green,
              now: now,
            ),
          ),
        ),
      ),
    );

    final data = tester.widget<LineChart>(find.byType(LineChart)).data;
    // Data hanya ±16 jam, tetapi sumbu tetap mencakup 7 hari penuh.
    expect(data.maxX - data.minX, 7 * 24 * 60);
    // Garis ambang gas 230 ppm tampil walau data jauh di bawahnya.
    expect(data.extraLinesData.horizontalLines.map((l) => l.y), contains(230));
    expect(data.maxY, greaterThan(230));
    final labels = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .where((s) => RegExp(r'^\d\d[:/]\d\d$').hasMatch(s))
        .toList();
    expect(labels, isNotEmpty);
    for (final l in labels) {
      expect(l, matches(RegExp(r'^\d\d/12$')));
    }
    expect(tester.takeException(), isNull);
  });
}

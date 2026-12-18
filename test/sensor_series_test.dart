import 'package:flutter_test/flutter_test.dart';
import 'package:smart_house_app/models/sensor_history.dart';
import 'package:smart_house_app/models/subsystem_status.dart';
import 'package:smart_house_app/services/mock_smart_house_service.dart';

void main() {
  final t = DateTime(2026, 12, 14, 10);
  // Titik grafik = rata-rata bucket: puncak 249 teredam jadi 191.
  final buckets = [
    HistoryPoint(timestamp: t, value: 174),
    HistoryPoint(timestamp: t.add(const Duration(minutes: 24)), value: 191),
  ];

  test('statistik dan pengukuran terakhir memakai data mentah bila ada', () {
    final latest = t.add(const Duration(minutes: 40));
    final s = SensorSeries(
      parameterName: 'Kadar Gas',
      unit: 'ppm',
      points: buckets,
      stats: (count: 36, average: 183.3, min: 140, max: 249, latest: latest),
      recent: [
        for (var i = 0; i < 6; i++)
          HistoryPoint(
            timestamp: latest.subtract(Duration(minutes: i)),
            value: 200.0 + i,
          ),
      ],
    );

    expect(s.count, 36);
    expect(s.max, 249);
    expect(s.min, 140);
    expect(s.average, 183.3);
    expect(s.latestTimestamp, latest);
    expect(s.recentPoints.length, 5);
    expect(s.recentPoints.first.timestamp, latest);
  });

  test('tanpa data mentah (mock), dihitung dari titik grafik', () {
    final s = SensorSeries(parameterName: 'Gas', unit: 'ppm', points: buckets);

    expect(s.count, 2);
    expect(s.max, 191);
    expect(s.average, 182.5);
    expect(s.latestTimestamp, buckets.last.timestamp);
    expect(s.recentPoints.map((p) => p.value), [191, 174]);
  });

  test('formatReading tanpa ,0 untuk angka bulat', () {
    expect(formatReading(68), '68');
    expect(formatReading(28.4), '28.4');
    expect(formatReading(12.25), '12.3');
  });

  test('riwayat mock berjarak satu bucket agar grafik tidak terputus', () async {
    final service = MockSmartHouseService();
    for (final period in HistoryPeriod.values) {
      for (final type in SubsystemType.values) {
        for (final s in await service.fetchHistory(type, period)) {
          for (var i = 1; i < s.points.length; i++) {
            final gap = s.points[i].timestamp.difference(
              s.points[i - 1].timestamp,
            );
            // Sama dengan aturan putus garis di HistoryLineChart.
            expect(gap.inMinutes, lessThanOrEqualTo(period.bucketMinutes * 2));
          }
          expect(s.simulatedCount, s.points.length);
          for (final p in s.points) {
            expect(p.min! <= p.value && p.value <= p.max!, isTrue);
          }
          if (s.parameterName == 'Slot Terisi') {
            expect(s.points.every((p) => p.value == p.value.roundToDouble()), isTrue);
          }
        }
      }
    }
  });
}

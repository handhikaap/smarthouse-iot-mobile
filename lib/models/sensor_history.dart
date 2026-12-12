/// Pilihan filter periode wajib sesuai modul IoT (1, 3, 7, 14, dan 30 hari).
enum HistoryPeriod {
  day1(1, '1 Hari'),
  day3(3, '3 Hari'),
  day7(7, '7 Hari'),
  day14(14, '14 Hari'),
  day30(30, '30 Hari');

  final int days;
  final String label;

  const HistoryPeriod(this.days, this.label);
}

/// Satu titik pengukuran historis pada waktu tertentu.
class HistoryPoint {
  final DateTime timestamp;
  final double value;

  const HistoryPoint({required this.timestamp, required this.value});
}

/// Kumpulan data historis untuk satu parameter sensor (misal: Suhu dalam °C),
/// lengkap dengan perhitungan statistik (rata-rata, min, maks, jumlah data).
class SensorSeries {
  final String parameterName;
  final String unit;
  final List<HistoryPoint> points;

  const SensorSeries({
    required this.parameterName,
    required this.unit,
    required this.points,
  });

  int get count => points.length;

  double get average {
    if (points.isEmpty) return 0;
    final total = points.fold<double>(0, (sum, p) => sum + p.value);
    return total / points.length;
  }

  double get min {
    if (points.isEmpty) return 0;
    return points.map((p) => p.value).reduce((a, b) => a < b ? a : b);
  }

  double get max {
    if (points.isEmpty) return 0;
    return points.map((p) => p.value).reduce((a, b) => a > b ? a : b);
  }

  DateTime? get latestTimestamp =>
      points.isEmpty ? null : points.last.timestamp;
}

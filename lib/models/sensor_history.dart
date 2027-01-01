/// Pilihan filter periode: wajib modul IoT (1, 3, 7, 14, 30 hari) + 5 hari.
enum HistoryPeriod {
  day1(1, '1 Hari'),
  day3(3, '3 Hari'),
  day5(5, '5 Hari'),
  day7(7, '7 Hari'),
  day14(14, '14 Hari'),
  day30(30, '30 Hari');

  final int days;
  final String label;

  const HistoryPeriod(this.days, this.label);

  /// Lebar bucket grafik dalam menit; harus sama dengan get_history
  /// (rentang periode dibagi 60 bucket → days * 24 menit).
  int get bucketMinutes => days * 24;
}

/// Satu titik pengukuran historis pada waktu tertentu.
class HistoryPoint {
  final DateTime timestamp;
  final double value;

  /// Rentang nilai di bucket ini (titik grafik Supabase); null bila tidak ada.
  final double? min;
  final double? max;

  const HistoryPoint({
    required this.timestamp,
    required this.value,
    this.min,
    this.max,
  });
}

/// Angka bulat tanpa ",0" (68 %, bukan 68.0 %), selain itu satu desimal.
String formatReading(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

/// Statistik periode yang dihitung dari data mentah (bukan dari titik grafik).
typedef SeriesStats = ({
  int count,
  double average,
  double min,
  double max,
  DateTime latest,
});

/// Kumpulan data historis untuk satu parameter sensor (misal: Suhu dalam °C),
/// lengkap dengan perhitungan statistik (rata-rata, min, maks, jumlah data).
class SensorSeries {
  final String parameterName;
  final String unit;

  /// Titik grafik. Dari Supabase ini rata-rata per bucket waktu.
  final List<HistoryPoint> points;

  /// Statistik dari data mentah. Null: dihitung dari [points].
  final SeriesStats? stats;

  /// Pengukuran mentah terbaru (terbaru dulu). Kosong: diambil dari [points].
  final List<HistoryPoint> recent;

  /// Ambang bahaya dari server (mis. gas 230 ppm); null bila tidak ada.
  final double? alertThreshold;

  /// Jumlah data periode ini yang berasal dari simulator/seed demo, bukan sensor.
  final int simulatedCount;

  const SensorSeries({
    required this.parameterName,
    required this.unit,
    required this.points,
    this.stats,
    this.recent = const [],
    this.alertThreshold,
    this.simulatedCount = 0,
  });

  int get count => stats?.count ?? points.length;

  double get average {
    if (stats != null) return stats!.average;
    if (points.isEmpty) return 0;
    final total = points.fold<double>(0, (sum, p) => sum + p.value);
    return total / points.length;
  }

  double get min {
    if (stats != null) return stats!.min;
    if (points.isEmpty) return 0;
    return points.map((p) => p.value).reduce((a, b) => a < b ? a : b);
  }

  double get max {
    if (stats != null) return stats!.max;
    if (points.isEmpty) return 0;
    return points.map((p) => p.value).reduce((a, b) => a > b ? a : b);
  }

  DateTime? get latestTimestamp =>
      stats?.latest ?? (points.isEmpty ? null : points.last.timestamp);

  /// Maksimal 5 pengukuran terakhir, terbaru dulu.
  List<HistoryPoint> get recentPoints => recent.isNotEmpty
      ? recent.take(5).toList()
      : points.reversed.take(5).toList();
}

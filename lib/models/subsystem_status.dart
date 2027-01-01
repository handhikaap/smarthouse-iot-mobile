/// Empat subsistem pada Smart House 1.
enum SubsystemType { parking, laundryLight, safety, energy }

/// Satu nilai pengukuran, contoh: Suhu 28.5 °C.
class Metric {
  final String label;
  final String value;
  final String unit;

  const Metric({required this.label, required this.value, this.unit = ''});
}

/// Ringkasan kondisi satu subsistem (dipakai di kartu Dashboard).
class SubsystemStatus {
  final SubsystemType type;
  final String title;
  final bool isOnline;

  /// true jika ada kondisi bahaya (gas bocor, api, baterai rendah, dll).
  final bool hasAlert;
  final List<Metric> _metrics;

  const SubsystemStatus({
    required this.type,
    required this.title,
    required this.isOnline,
    required this.hasAlert,
    required this._metrics,
  });

  /// Saat offline, nilai tersimpan hanyalah pembacaan lama, bukan kondisi
  /// sekarang: tampilkan '-' agar tidak terlihat seperti data langsung.
  List<Metric> get metrics => isOnline
      ? _metrics
      : [for (final m in _metrics) Metric(label: m.label, value: '-')];
}

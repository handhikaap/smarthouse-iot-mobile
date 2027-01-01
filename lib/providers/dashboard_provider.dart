import 'dart:async';

import 'package:flutter/widgets.dart';

import '../models/subsystem_status.dart';
import '../services/smart_house_service.dart';

/// Penyimpan "state" Dashboard. Layar hanya MEMBACA dari sini,
/// sehingga logika (ambil data, refresh berkala) tidak bercampur dengan UI.
class DashboardProvider extends ChangeNotifier {
  final SmartHouseService _service;
  Timer? _timer;
  late final AppLifecycleListener _lifecycle;

  /// Nomor permintaan terakhir yang hasilnya sudah dipakai. Jawaban lama yang
  /// tiba belakangan (jaringan lambat) dibuang agar tidak menimpa data baru.
  int _requestSeq = 0;
  int _appliedSeq = 0;

  DashboardProvider(this._service) {
    refresh();
    _startTimer();
    // Di latar belakang tidak ada yang melihat Dashboard: hemat baterai/kuota.
    // Notifikasi bahaya tetap dipantau NotificationProvider.
    _lifecycle = AppLifecycleListener(
      onHide: () => _timer?.cancel(),
      onShow: () {
        refresh();
        _startTimer();
      },
    );
  }

  void _startTimer() {
    _timer?.cancel();
    // Perbarui data otomatis tiap 5 detik.
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => refresh());
  }

  List<SubsystemStatus> _subsystems = [];
  bool _isLoading = true;
  bool? _disposed;
  String? _error;
  DateTime? _lastUpdated;

  List<SubsystemStatus> get subsystems => _subsystems;
  bool get isLoading => _isLoading;
  String? get error => _error;
  DateTime? get lastUpdated => _lastUpdated;

  int get onlineCount => _subsystems.where((s) => s.isOnline).length;
  List<SubsystemStatus> get alerts =>
      _subsystems.where((s) => s.hasAlert).toList();

  /// Pembacaan terakhir (maks. 30) per metrik angka, untuk garis kecil di
  /// Beranda. Hanya di memori; riwayat lengkap ada di halaman Detail.
  final Map<(SubsystemType, String), List<double>> _trends = {};

  List<double> trendOf(SubsystemType type, String label) =>
      _trends[(type, label)] ?? const [];

  void _recordTrends() {
    for (final s in _subsystems) {
      // Terputus: jangan sambungkan garis melewati jeda tanpa data.
      if (!s.isOnline) _trends.removeWhere((key, _) => key.$1 == s.type);
      for (final m in s.metrics) {
        final value = double.tryParse(m.value.replaceAll(',', '.'));
        if (value == null) continue;
        final all = [...trendOf(s.type, m.label), value];
        _trends[(s.type, m.label)] = all.length > 30 ? all.sublist(1) : all;
      }
    }
  }

  Future<void> refresh() async {
    final seq = ++_requestSeq;
    try {
      final result = await _service.fetchSubsystems();
      if (_disposed == true || seq < _appliedSeq) return;
      _appliedSeq = seq;
      _subsystems = result;
      _recordTrends();
      _error = null;
      _lastUpdated = DateTime.now();
    } catch (e) {
      if (_disposed == true || seq < _appliedSeq) return;
      _error = 'Gagal memuat data. Periksa koneksi.';
    }
    _isLoading = false;
    notifyListeners(); // beri tahu UI untuk menggambar ulang
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel(); // hentikan timer agar tidak bocor memori
    _lifecycle.dispose();
    super.dispose();
  }
}

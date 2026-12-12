import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/subsystem_status.dart';
import '../services/smart_house_service.dart';

/// Penyimpan "state" Dashboard. Layar hanya MEMBACA dari sini,
/// sehingga logika (ambil data, refresh berkala) tidak bercampur dengan UI.
class DashboardProvider extends ChangeNotifier {
  final SmartHouseService _service;
  Timer? _timer;

  DashboardProvider(this._service) {
    refresh();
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

  Future<void> refresh() async {
    try {
      final result = await _service.fetchSubsystems();
      if (_disposed == true) return;
      _subsystems = result;
      _error = null;
      _lastUpdated = DateTime.now();
    } catch (e) {
      if (_disposed == true) return;
      _error = 'Gagal memuat data. Periksa koneksi.';
    }
    _isLoading = false;
    notifyListeners(); // beri tahu UI untuk menggambar ulang
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel(); // hentikan timer agar tidak bocor memori
    super.dispose();
  }
}

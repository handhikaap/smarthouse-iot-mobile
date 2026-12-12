import 'package:flutter/foundation.dart';

import '../models/device_control.dart';
import '../services/smart_house_service.dart';

/// Mengelola state halaman Kontrol: daftar perangkat, status pengiriman perintah
/// per perangkat, serta riwayat eksekusi perintah (Mengirim -> Berhasil/Gagal).
class ControlProvider extends ChangeNotifier {
  final SmartHouseService _service;

  ControlProvider(this._service) {
    loadAll();
  }

  List<ControllableDevice> _devices = [];
  List<ControlLog> _logs = [];
  final Set<ControlDeviceId> _busyIds = {};
  bool _isLoading = true;
  bool? _disposed;
  String? _error;

  List<ControllableDevice> get devices => _devices;
  List<ControlLog> get logs => _logs;
  bool get isLoading => _isLoading;
  String? get error => _error;

  bool isDeviceBusy(ControlDeviceId id) => _busyIds.contains(id);

  Future<void> loadAll() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final devicesFuture = _service.fetchControllableDevices();
      final logsFuture = _service.fetchControlLogs();
      final loadedDevices = await devicesFuture;
      final loadedLogs = await logsFuture;
      if (_disposed == true) return;
      _devices = loadedDevices;
      _logs = loadedLogs;
    } catch (e, st) {
      if (_disposed == true) return;
      debugPrint('ControlProvider.loadAll gagal: $e\n$st');
      _error = 'Gagal memuat data kontrol perangkat.';
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Mengirim perintah aksi manual (misal Buka/Tutup, ON/OFF) atau ganti mode Otomatis.
  /// Mengembalikan `true` jika perintah berhasil dikonfirmasi perangkat.
  Future<bool> executeCommand({
    required ControllableDevice device,
    bool? targetActive,
    bool? targetAutoMode,
  }) async {
    if (_busyIds.contains(device.id)) return false;

    _busyIds.add(device.id);

    final pendingLabel = targetActive != null
        ? (targetActive ? device.actionOnLabel : device.actionOffLabel)
        : ((targetAutoMode ?? false)
            ? 'Aktifkan Mode Otomatis'
            : 'Ubah ke Mode Manual');

    final tempLog = ControlLog(
      id: 'pending-${device.id.name}',
      deviceName: device.name,
      commandLabel: pendingLabel,
      timestamp: DateTime.now(),
      status: CommandExecutionStatus.sending,
      actor: 'Mobile App',
    );
    _logs = [tempLog, ..._logs];
    notifyListeners();

    try {
      final updated = await _service.sendDeviceCommand(
        deviceId: device.id,
        targetActive: targetActive,
        targetAutoMode: targetAutoMode,
      );

      if (_disposed == true) return false;
      _devices = [
        for (final d in _devices)
          if (d.id == device.id) updated else d,
      ];
      _logs = await _service.fetchControlLogs();
      if (_disposed == true) return false;
      _busyIds.remove(device.id);
      notifyListeners();
      return true;
    } catch (e) {
      if (_disposed == true) return false;
      _logs = [
        ControlLog(
          id: 'failed-${DateTime.now().millisecondsSinceEpoch}',
          deviceName: device.name,
          commandLabel: pendingLabel,
          timestamp: DateTime.now(),
          status: CommandExecutionStatus.failed,
          actor: 'Mobile App',
        ),
        ..._logs.where((l) => l.id != tempLog.id),
      ];
      _busyIds.remove(device.id);
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

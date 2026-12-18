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
  final Map<ControlDeviceId, CommandPhase> _phases = {};
  bool _isLoading = true;
  bool? _disposed;
  String? _error;

  List<ControllableDevice> get devices => _devices;
  List<ControlLog> get logs => _logs;
  bool get isLoading => _isLoading;
  String? get error => _error;

  bool isDeviceBusy(ControlDeviceId id) => _phases.containsKey(id);

  /// Tahap perintah yang sedang berjalan untuk perangkat ini, atau null.
  CommandPhase? phaseOf(ControlDeviceId id) => _phases[id];

  Future<void> loadAll() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Ditunggu bersamaan: galat salah satunya tidak lolos tak tertangani.
      final (loadedDevices, loadedLogs) = await (
        _service.fetchControllableDevices(),
        _service.fetchControlLogs(),
      ).wait;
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

  /// Mengirim perintah aksi manual (misal Buka/Tutup, ON/OFF) atau ganti mode
  /// Otomatis. Mengembalikan null bila perangkat mengonfirmasi perintah,
  /// selain itu alasan kegagalannya. Status perangkat di layar hanya berubah
  /// dari jawaban perangkat, tidak pernah dari tombol yang ditekan.
  Future<CommandFailure?> executeCommand({
    required ControllableDevice device,
    bool? targetActive,
    bool? targetAutoMode,
  }) async {
    if (_phases.containsKey(device.id)) {
      return const CommandFailure(
        CommandFailureKind.busy,
        'Tunggu perintah sebelumnya selesai.',
      );
    }

    _phases[device.id] = CommandPhase.sending;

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

    ControlLog localLog(CommandExecutionStatus status) => ControlLog(
      id: '${status.name}-${DateTime.now().millisecondsSinceEpoch}',
      deviceName: device.name,
      commandLabel: pendingLabel,
      timestamp: DateTime.now(),
      status: status,
      actor: 'Mobile App',
    );

    final ControllableDevice updated;
    try {
      updated = await _service.sendDeviceCommand(
        deviceId: device.id,
        targetActive: targetActive,
        targetAutoMode: targetAutoMode,
        onAccepted: () {
          if (_disposed == true || !_phases.containsKey(device.id)) return;
          _phases[device.id] = CommandPhase.awaitingDevice;
          notifyListeners();
        },
      );
    } catch (e) {
      if (_disposed == true) return null;
      final failure = e is CommandFailure
          ? e
          : const CommandFailure(
              CommandFailureKind.unconfirmed,
              'Hasil perintah belum terbaca. Muat ulang untuk melihat status '
              'perangkat.',
            );
      // Perangkat bisa saja sudah bergerak (ack terlambat, ditolak setengah
      // jalan): ambil lagi status yang dikonfirmasi, jangan menebak.
      try {
        final confirmed = await _service.fetchControllableDevices();
        if (_disposed == true) return failure;
        _devices = confirmed;
      } catch (_) {}
      _logs = [
        localLog(CommandExecutionStatus.failed),
        ..._logs.where((l) => l.id != tempLog.id),
      ];
      _phases.remove(device.id);
      notifyListeners();
      return failure;
    }

    if (_disposed == true) return null;
    _devices = [
      for (final d in _devices)
        if (d.id == device.id) updated else d,
    ];
    // Perintah sudah dikonfirmasi; gagal memuat riwayat tidak mengubah itu.
    try {
      final logs = await _service.fetchControlLogs();
      if (_disposed == true) return null;
      _logs = logs;
    } catch (_) {
      _logs = [
        localLog(CommandExecutionStatus.success),
        ..._logs.where((l) => l.id != tempLog.id),
      ];
    }
    _phases.remove(device.id);
    notifyListeners();
    return null;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_notification.dart';
import '../services/alert_notifier.dart';
import '../services/smart_house_service.dart';

/// Mengelola daftar notifikasi, filter belum dibaca, dan hitungan badge merah.
///
/// Peringatan baru (kritis/peringatan, belum dibaca) juga diteruskan ke
/// [AlertNotifier] agar muncul di status bar Android.
class NotificationProvider extends ChangeNotifier {
  final SmartHouseService _service;
  final AlertNotifier _alertNotifier;
  Timer? _timer;

  NotificationProvider(
    this._service, {
    this._alertNotifier = const NoopAlertNotifier(),
  }) {
    refresh();
    _startTimer();
  }

  /// Notifikasi yang sudah pernah dilihat, agar tidak dikirim ke status bar dua kali.
  final Set<String> _knownIds = {};

  /// Hanya notifikasi yang dibuat setelah waktu ini yang dikirim ke status bar,
  /// supaya riwayat lama tidak muncul serentak saat login atau sakelar dinyalakan.
  /// Diberi kelonggaran 1 menit untuk selisih jam HP dengan server.
  DateTime _pushSince = _pushStartTime();

  static DateTime _pushStartTime() =>
      DateTime.now().subtract(const Duration(minutes: 1));

  List<AppNotification> _notifications = [];
  bool _onlyUnread = false;
  bool _alertsEnabled = true;
  bool _isLoading = true;
  bool? _disposed;
  String? _error;

  List<AppNotification> get notifications => _onlyUnread
      ? _notifications.where((n) => !n.isRead).toList()
      : _notifications;

  bool get onlyUnread => _onlyUnread;
  bool get alertsEnabled => _alertsEnabled;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// Saat notifikasi dinonaktifkan, badge angka merah otomatis disembunyikan (0).
  int get unreadCount =>
      _alertsEnabled ? _notifications.where((n) => !n.isRead).length : 0;

  void _startTimer() {
    _timer?.cancel();
    if (!_alertsEnabled || _disposed == true) return;
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => refresh());
  }

  /// Dipanggil otomatis saat pengguna mengubah sakelar ON/OFF notifikasi.
  void setAlertsEnabled(bool enabled) {
    if (_alertsEnabled == enabled) return;
    _alertsEnabled = enabled;
    if (enabled) {
      _pushSince = _pushStartTime();
      _startTimer();
      refresh();
    } else {
      _timer?.cancel();
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    if (!_alertsEnabled) return;
    try {
      final list = await _service.fetchNotifications();
      if (_disposed == true) return;
      _pushNewAlerts(list);
      _notifications = list;
      _error = null;
    } catch (e) {
      if (_disposed == true) return;
      _error = 'Gagal memuat daftar notifikasi.';
    }
    _isLoading = false;
    notifyListeners();
  }

  void _pushNewAlerts(List<AppNotification> list) {
    // Daftar terurut terbaru dulu; kirim dari yang terlama agar urutan di status bar benar.
    for (final n in list.reversed) {
      if (!_knownIds.add(n.id)) continue;
      if (n.isRead ||
          n.severity == NotificationSeverity.info ||
          !n.timestamp.isAfter(_pushSince)) {
        continue;
      }
      unawaited(_alertNotifier.show(n));
    }
  }

  void setOnlyUnread(bool value) {
    if (_onlyUnread == value) return;
    _onlyUnread = value;
    notifyListeners();
  }

  Future<void> markAsRead(String id) async {
    await _service.markNotificationRead(id);
    if (_disposed == true) return;
    await refresh();
  }

  Future<void> markAllAsRead() async {
    await _service.markAllNotificationsRead();
    if (_disposed == true) return;
    await refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}

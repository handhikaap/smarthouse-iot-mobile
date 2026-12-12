import 'package:flutter/material.dart';

/// Menyimpan pengaturan aplikasi: alamat URL server backend, mode tema, dan preferensi notifikasi.
class SettingsProvider extends ChangeNotifier {
  String _serverBaseUrl = 'http://192.168.1.100:8000/api';
  ThemeMode _themeMode = ThemeMode.light;
  bool _alertsEnabled = true;

  String get serverBaseUrl => _serverBaseUrl;
  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  bool get alertsEnabled => _alertsEnabled;

  void setDarkMode(bool isDark) {
    final next = isDark ? ThemeMode.dark : ThemeMode.light;
    if (_themeMode == next) return;
    _themeMode = next;
    notifyListeners();
  }

  void setAlertsEnabled(bool enabled) {
    if (_alertsEnabled == enabled) return;
    _alertsEnabled = enabled;
    notifyListeners();
  }

  /// Memvalidasi dan memperbarui URL backend (harus diawali http:// atau https://).
  bool updateServerUrl(String rawUrl) {
    final cleaned = rawUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(cleaned);
    final isValid = uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
    if (!isValid) return false;

    _serverBaseUrl = cleaned;
    notifyListeners();
    return true;
  }
}

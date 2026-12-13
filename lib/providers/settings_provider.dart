import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Menyimpan pengaturan aplikasi: alamat URL server backend, mode tema, dan preferensi notifikasi.
///
/// Bila [SharedPreferences] diberikan, nilai dibaca saat dibuat dan disimpan
/// setiap kali berubah, sehingga tidak ter-reset saat aplikasi ditutup.
/// Tanpa itu (mis. di `flutter test`), pengaturan hanya disimpan di memori.
class SettingsProvider extends ChangeNotifier {
  static const defaultServerBaseUrl = 'http://192.168.1.100:8000/api';

  static const _keyDarkMode = 'settings.dark_mode';
  static const _keyAlertsEnabled = 'settings.alerts_enabled';
  static const _keyServerBaseUrl = 'settings.server_base_url';

  final SharedPreferences? _prefs;

  SettingsProvider([this._prefs])
    : _themeMode = (_prefs?.getBool(_keyDarkMode) ?? false)
          ? ThemeMode.dark
          : ThemeMode.light,
      _alertsEnabled = _prefs?.getBool(_keyAlertsEnabled) ?? true,
      _serverBaseUrl =
          _prefs?.getString(_keyServerBaseUrl) ?? defaultServerBaseUrl;

  String _serverBaseUrl;
  ThemeMode _themeMode;
  bool _alertsEnabled;

  String get serverBaseUrl => _serverBaseUrl;
  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  bool get alertsEnabled => _alertsEnabled;

  void setDarkMode(bool isDark) {
    final next = isDark ? ThemeMode.dark : ThemeMode.light;
    if (_themeMode == next) return;
    _themeMode = next;
    _prefs?.setBool(_keyDarkMode, isDark);
    notifyListeners();
  }

  void setAlertsEnabled(bool enabled) {
    if (_alertsEnabled == enabled) return;
    _alertsEnabled = enabled;
    _prefs?.setBool(_keyAlertsEnabled, enabled);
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
    _prefs?.setString(_keyServerBaseUrl, cleaned);
    notifyListeners();
    return true;
  }
}

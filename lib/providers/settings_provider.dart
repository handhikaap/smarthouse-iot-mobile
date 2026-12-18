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

  // Tema: kunci tidak ada = ikuti sistem; true/false = gelap/terang pilihan
  // pengguna (format lama tetap terbaca).
  SettingsProvider([this._prefs])
    : _themeMode = switch (_prefs?.getBool(_keyDarkMode)) {
        null => ThemeMode.system,
        true => ThemeMode.dark,
        false => ThemeMode.light,
      },
      _alertsEnabled = _prefs?.getBool(_keyAlertsEnabled) ?? true,
      _serverBaseUrl =
          _prefs?.getString(_keyServerBaseUrl) ?? defaultServerBaseUrl;

  String _serverBaseUrl;
  ThemeMode _themeMode;
  bool _alertsEnabled;

  String get serverBaseUrl => _serverBaseUrl;
  ThemeMode get themeMode => _themeMode;
  bool get alertsEnabled => _alertsEnabled;

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    if (mode == ThemeMode.system) {
      _prefs?.remove(_keyDarkMode);
    } else {
      _prefs?.setBool(_keyDarkMode, mode == ThemeMode.dark);
    }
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

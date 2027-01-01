import 'package:flutter/foundation.dart';

import '../models/auth_session.dart';
import '../services/smart_house_service.dart';

/// Mengelola status autentikasi (sudah login atau belum) dan data akun aktif.
class AuthProvider extends ChangeNotifier {
  final SmartHouseService _service;

  AuthProvider(this._service) {
    _restoreSession();
  }

  UserAccount? _user;
  bool _isRestoring = true;
  bool _isLoading = false;
  bool? _disposed;
  String? _error;

  UserAccount? get user => _user;
  bool get isAuthenticated => _user != null;

  /// `true` selama sesi tersimpan sedang dibaca saat aplikasi dibuka.
  bool get isRestoring => _isRestoring;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> _restoreSession() async {
    UserAccount? account;
    try {
      account = await _service.restoreSession();
    } catch (_) {
      account = null; // sesi rusak/tidak terbaca: minta login ulang
    }
    if (_disposed == true) return;
    _user = account;
    _isRestoring = false;
    notifyListeners();
  }

  Future<bool> login({required String email, required String password}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final account = await _service.login(email: email, password: password);
      if (_disposed == true) return false;
      _user = account;
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (_disposed == true) return false;
      _error = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    await _service.logout();
    if (_disposed == true) return;
    _user = null;
    _error = null;
    notifyListeners();
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

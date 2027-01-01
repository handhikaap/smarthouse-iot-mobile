import '../models/app_notification.dart';

/// Menampilkan peringatan di luar aplikasi (status bar Android).
///
/// [NotificationProvider] memanggil [show] untuk setiap peringatan baru;
/// implementasinya dipilih di `main.dart`.
abstract class AlertNotifier {
  Future<void> show(AppNotification notification);
}

/// Tidak menampilkan apa-apa: dipakai di web/desktop dan `flutter test`.
class NoopAlertNotifier implements AlertNotifier {
  const NoopAlertNotifier();

  @override
  Future<void> show(AppNotification notification) async {}
}

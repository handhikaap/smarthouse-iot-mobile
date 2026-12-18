import '../models/app_notification.dart';
import '../models/auth_session.dart';
import '../models/device_control.dart';
import '../models/sensor_history.dart';
import '../models/subsystem_status.dart';

/// Kontrak: "apa saja yang bisa diminta aplikasi dari sistem".
///
/// Sekarang diisi data dummy ([MockSmartHouseService]).
/// Nanti diganti versi yang memanggil REST API backend,
/// tanpa perlu mengubah layar/provider sama sekali.
abstract class SmartHouseService {
  Future<UserAccount> login({required String email, required String password});

  /// Akun dari sesi login yang tersimpan di perangkat, atau `null` bila belum
  /// pernah login / sudah logout. Dipanggil sekali saat aplikasi dibuka.
  Future<UserAccount?> restoreSession();

  Future<void> logout();

  Future<List<SubsystemStatus>> fetchSubsystems();

  Future<List<SensorSeries>> fetchHistory(
    SubsystemType type,
    HistoryPeriod period,
  );

  Future<List<ControllableDevice>> fetchControllableDevices();

  Future<List<ControlLog>> fetchControlLogs();

  /// Selesai dengan status perangkat yang sudah dikonfirmasi ESP32.
  /// [onAccepted] dipanggil saat server sudah menyimpan perintah dan kini
  /// menunggu perangkat. Gagal: melempar [CommandFailure].
  Future<ControllableDevice> sendDeviceCommand({
    required ControlDeviceId deviceId,
    bool? targetActive,
    bool? targetAutoMode,
    void Function()? onAccepted,
  });

  Future<List<AppNotification>> fetchNotifications();

  Future<void> markNotificationRead(String notificationId);

  Future<void> markAllNotificationsRead();

  /// Membatalkan "tandai dibaca" untuk notifikasi tertentu.
  Future<void> markNotificationsUnread(Set<String> notificationIds);
}

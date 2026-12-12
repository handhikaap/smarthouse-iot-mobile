import 'subsystem_status.dart';

/// Tingkat keparahan notifikasi pada Smart House 1.
enum NotificationSeverity { critical, warning, info }

/// Satu pesan notifikasi / peringatan sistem.
class AppNotification {
  final String id;
  final String title;
  final String message;
  final SubsystemType subsystemType;
  final NotificationSeverity severity;
  final DateTime timestamp;
  final bool isRead;

  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.subsystemType,
    required this.severity,
    required this.timestamp,
    this.isRead = false,
  });

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      title: title,
      message: message,
      subsystemType: subsystemType,
      severity: severity,
      timestamp: timestamp,
      isRead: isRead ?? this.isRead,
    );
  }
}

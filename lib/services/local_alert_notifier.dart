import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/app_notification.dart';
import 'alert_notifier.dart';

/// [AlertNotifier] Android: peringatan muncul di status bar lewat
/// `flutter_local_notifications`.
class LocalAlertNotifier implements AlertNotifier {
  final FlutterLocalNotificationsPlugin _plugin;

  LocalAlertNotifier._(this._plugin);

  static const _channel = AndroidNotificationDetails(
    'house_alerts',
    'Peringatan Rumah',
    channelDescription: 'Peringatan gas, api, baterai, dan subsistem offline',
    importance: Importance.high,
    priority: Priority.high,
    category: AndroidNotificationCategory.alarm,
  );

  /// Menyiapkan plugin dan meminta izin notifikasi (Android 13+).
  static Future<LocalAlertNotifier> create() async {
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    await plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    return LocalAlertNotifier._(plugin);
  }

  @override
  Future<void> show(AppNotification notification) async {
    try {
      await _plugin.show(
        // Id notifikasi Android harus int; turunkan dari id (UUID) yang stabil.
        id: notification.id.hashCode & 0x7fffffff,
        title: notification.title,
        body: notification.message,
        notificationDetails: const NotificationDetails(android: _channel),
      );
    } catch (e) {
      debugPrint('Gagal menampilkan notifikasi sistem: $e');
    }
  }
}

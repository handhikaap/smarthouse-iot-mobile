import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_house_app/models/app_notification.dart';
import 'package:smart_house_app/models/auth_session.dart';
import 'package:smart_house_app/models/subsystem_status.dart';
import 'package:smart_house_app/providers/auth_provider.dart';
import 'package:smart_house_app/providers/notification_provider.dart';
import 'package:smart_house_app/providers/settings_provider.dart';
import 'package:smart_house_app/services/alert_notifier.dart';
import 'package:smart_house_app/services/mock_smart_house_service.dart';
import 'package:smart_house_app/widgets/notification_tile.dart';

/// Service dummy yang daftar notifikasi dan sesinya bisa diatur dari tes.
class _FakeService extends MockSmartHouseService {
  List<AppNotification> notifications = [];
  UserAccount? savedSession;

  @override
  Future<List<AppNotification>> fetchNotifications() async => notifications;

  @override
  Future<UserAccount?> restoreSession() async => savedSession;

  /// true = server menolak / koneksi putus saat menandai dibaca.
  bool failMarkRead = false;

  @override
  Future<void> markNotificationRead(String id) async {
    if (failMarkRead) throw Exception('offline');
    notifications = [
      for (final n in notifications) n.id == id ? n.copyWith(isRead: true) : n,
    ];
  }

  @override
  Future<void> markAllNotificationsRead() async {
    if (failMarkRead) throw Exception('offline');
    notifications = [for (final n in notifications) n.copyWith(isRead: true)];
  }

  @override
  Future<void> markNotificationsUnread(Set<String> ids) async {
    if (failMarkRead) throw Exception('offline');
    notifications = [
      for (final n in notifications)
        ids.contains(n.id) ? n.copyWith(isRead: false) : n,
    ];
  }
}

class _RecordingNotifier implements AlertNotifier {
  final shown = <String>[];

  @override
  Future<void> show(AppNotification notification) async =>
      shown.add(notification.id);
}

AppNotification _notif(
  String id, {
  Duration age = Duration.zero,
  NotificationSeverity severity = NotificationSeverity.critical,
  bool isRead = false,
}) => AppNotification(
  id: id,
  title: 'Judul $id',
  message: 'Pesan $id',
  subsystemType: SubsystemType.safety,
  severity: severity,
  timestamp: DateTime.now().subtract(age),
  isRead: isRead,
);

void main() {
  group('SettingsProvider', () {
    test('mode gelap, notifikasi, dan URL server tersimpan setelah aplikasi ditutup', () async {
      SharedPreferences.setMockInitialValues({});
      final first = SettingsProvider(await SharedPreferences.getInstance());
      expect(first.themeMode, ThemeMode.system);
      expect(first.alertsEnabled, isTrue);

      first.setThemeMode(ThemeMode.dark);
      first.setAlertsEnabled(false);
      expect(first.updateServerUrl('https://contoh.id/api/'), isTrue);

      // "Buka ulang aplikasi": instance baru membaca dari penyimpanan yang sama.
      final reopened = SettingsProvider(await SharedPreferences.getInstance());
      expect(reopened.themeMode, ThemeMode.dark);
      expect(reopened.alertsEnabled, isFalse);
      expect(reopened.serverBaseUrl, 'https://contoh.id/api');

      // Kembali ke "Sistem" menghapus pilihan, bukan menyimpan terang.
      reopened.setThemeMode(ThemeMode.system);
      final third = SettingsProvider(await SharedPreferences.getInstance());
      expect(third.themeMode, ThemeMode.system);
    });

    test('tanpa penyimpanan memakai nilai bawaan', () {
      final settings = SettingsProvider();
      expect(settings.themeMode, ThemeMode.system);
      expect(settings.alertsEnabled, isTrue);
      expect(settings.serverBaseUrl, SettingsProvider.defaultServerBaseUrl);
    });
  });

  group('NotificationProvider -> status bar', () {
    late _FakeService service;
    late _RecordingNotifier notifier;
    late NotificationProvider provider;

    setUp(() {
      service = _FakeService();
      notifier = _RecordingNotifier();
    });
    tearDown(() => provider.dispose());

    test('hanya peringatan baru yang belum dibaca dan bukan info', () async {
      service.notifications = [
        _notif('lama', age: const Duration(hours: 2)), // riwayat lama
        _notif('info', severity: NotificationSeverity.info),
        _notif('dibaca', isRead: true),
        _notif('gas'),
      ];
      provider = NotificationProvider(service, alertNotifier: notifier);
      await provider.refresh();
      expect(notifier.shown, ['gas']);

      // Polling berikutnya: 'gas' tidak dikirim ulang, 'api' yang baru dikirim.
      service.notifications = [_notif('api'), ...service.notifications];
      await provider.refresh();
      expect(notifier.shown, ['gas', 'api']);
    });

    test('senyap: tidak ke status bar, tapi riwayat tetap dimuat', () async {
      provider = NotificationProvider(service, alertNotifier: notifier);
      provider.setAlertsEnabled(false);
      service.notifications = [_notif('gas')];
      await provider.refresh();
      expect(notifier.shown, isEmpty);
      expect(provider.notifications.map((n) => n.id), ['gas']);
      expect(provider.unreadCount, 1); // badge disembunyikan oleh HomeShell
    });
  });

  group('NotificationProvider -> tandai dibaca', () {
    late _FakeService service;
    late NotificationProvider provider;

    setUp(() async {
      service = _FakeService()..notifications = [_notif('a'), _notif('b')];
      provider = NotificationProvider(service);
      await provider.refresh();
    });
    tearDown(() => provider.dispose());

    test('langsung terbaca di layar, lalu tersimpan', () async {
      final result = provider.markAsRead('a');
      expect(provider.unreadCount, 1); // sebelum server menjawab
      expect(await result, isTrue);
      expect(provider.unreadCount, 1);

      expect(await provider.markAllAsRead(), isTrue);
      expect(provider.unreadCount, 0);
    });

    test('gagal: tanda dibaca dikembalikan dan melapor false', () async {
      service.failMarkRead = true;

      final one = provider.markAsRead('a');
      expect(provider.unreadCount, 1);
      expect(await one, isFalse);
      expect(provider.unreadCount, 2);

      final all = provider.markAllAsRead();
      expect(provider.unreadCount, 0);
      expect(await all, isFalse);
      expect(provider.unreadCount, 2);
    });

    test('Batalkan mengembalikan yang tadi ditandai dibaca', () async {
      expect(await provider.markAllAsRead(), isTrue);
      expect(await provider.markUnread({'a', 'b'}), isTrue);
      expect(provider.unreadCount, 2);
      await provider.refresh(); // tersimpan di server, bukan hanya di layar
      expect(provider.unreadCount, 2);

      service.failMarkRead = true;
      await provider.markAllAsRead();
      expect(await provider.markUnread({'a'}), isFalse);
    });
  });

  group('relativeTime', () {
    final now = DateTime(2026, 12, 18, 14, 30);
    String at(DateTime t) => relativeTime(t, now);

    test('baru, menit, jam, kemarin, lalu tanggal', () {
      expect(at(now.subtract(const Duration(seconds: 20))), 'baru saja');
      expect(
        at(now.add(const Duration(seconds: 30))),
        'baru saja',
      ); // jam HP telat
      expect(at(DateTime(2026, 12, 18, 14, 25)), '5 menit lalu');
      expect(at(DateTime(2026, 12, 18, 11, 0)), '3 jam lalu');
      expect(at(DateTime(2026, 12, 17, 23, 10)), 'kemarin 23:10');
      expect(at(DateTime(2026, 12, 15, 8, 5)), '15/12 08:05');
    });
  });

  group('AuthProvider', () {
    test('memulihkan sesi login yang tersimpan', () async {
      final service = _FakeService()
        ..savedSession = const UserAccount(
          name: 'Edsel',
          email: 'edsel@contoh.id',
          role: 'Anggota',
          token: 'token',
        );
      final auth = AuthProvider(service);
      expect(auth.isRestoring, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(auth.isRestoring, isFalse);
      expect(auth.isAuthenticated, isTrue);
      expect(auth.user!.name, 'Edsel');
      auth.dispose();
    });

    test('tanpa sesi tersimpan tetap di halaman login', () async {
      final auth = AuthProvider(_FakeService());
      await Future<void>.delayed(Duration.zero);
      expect(auth.isRestoring, isFalse);
      expect(auth.isAuthenticated, isFalse);
      auth.dispose();
    });
  });
}

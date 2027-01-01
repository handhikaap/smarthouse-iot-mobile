import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_notification.dart';
import '../models/auth_session.dart';
import '../models/device_control.dart';
import '../models/sensor_history.dart';
import '../models/subsystem_status.dart';
import 'smart_house_service.dart';

/// Implementasi [SmartHouseService] di atas Supabase.
///
/// Data sensor & status aktuator ditulis oleh bridge MQTT di server;
/// aplikasi hanya membaca tabel dan menulis perintah ke `device_commands`.
/// Skema: `backend/supabase/migrations`.
class SupabaseSmartHouseService implements SmartHouseService {
  final SupabaseClient _client;

  /// Sedikit lebih lama dari batas tunggu ack di bridge (10 detik),
  /// supaya status "Gagal" dari bridge sempat terbaca.
  static const _commandTimeout = Duration(seconds: 12);
  static const _pollInterval = Duration(milliseconds: 400);

  /// Jika bridge mati mendadak, `is_online` di DB bisa nyangkut `true`.
  /// Subsistem dianggap offline bila `last_seen_at` lebih tua dari batas ini.
  static const onlineStaleThreshold = Duration(minutes: 2);

  static bool isFreshOnline({
    required bool dbOnline,
    required DateTime? lastSeenAt,
    DateTime? now,
  }) {
    if (!dbOnline || lastSeenAt == null) return false;
    final ref = (now ?? DateTime.now()).toUtc();
    return ref.difference(lastSeenAt.toUtc()) <= onlineStaleThreshold;
  }

  SupabaseSmartHouseService(this._client);

  // ---------------------------------------------------------------------------
  // Autentikasi
  // ---------------------------------------------------------------------------

  @override
  Future<UserAccount> login({
    required String email,
    required String password,
  }) async {
    final AuthResponse response;
    try {
      response = await _client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
    } on AuthException catch (e) {
      throw Exception(_authMessage(e));
    }

    final user = response.user;
    final session = response.session;
    if (user == null || session == null) {
      throw Exception('Login gagal. Coba lagi.');
    }

    final bool member;
    try {
      member = await _isHouseMember(user.id);
    } on PostgrestException catch (e) {
      await _client.auth.signOut();
      throw Exception('Gagal memeriksa keanggotaan rumah: ${e.message}');
    }
    if (!member) {
      await _client.auth.signOut();
      throw Exception(_notMemberMessage);
    }
    return _accountFor(user, session.accessToken);
  }

  /// `supabase_flutter` sudah menyimpan sesi (token) di perangkat dan
  /// memulihkannya saat `Supabase.initialize`; di sini tinggal dibaca.
  @override
  Future<UserAccount?> restoreSession() async {
    final session = _client.auth.currentSession;
    if (session == null) return null;
    try {
      if (!await _isHouseMember(session.user.id)) {
        // Keanggotaan dicabut sejak login terakhir: kembali ke halaman Login.
        await _client.auth.signOut();
        return null;
      }
    } catch (_) {
      // Tanpa internet: tetap masuk; data tetap dijaga RLS di server.
    }
    return _accountFor(session.user, session.accessToken);
  }

  static const _notMemberMessage =
      'Akun ini belum terdaftar sebagai anggota rumah. Hubungi admin kelompok.';

  /// Penegak aturan sebenarnya adalah RLS di database (`house_members`);
  /// pemeriksaan ini agar akun non-anggota mendapat pesan yang jelas.
  Future<bool> _isHouseMember(String userId) async {
    final row = await _client
        .from('house_members')
        .select('user_id')
        .eq('user_id', userId)
        .maybeSingle();
    return row != null;
  }

  Future<UserAccount> _accountFor(User user, String accessToken) async {
    Map<String, dynamic>? profile;
    try {
      profile = await _client
          .from('profiles')
          .select('name, role')
          .eq('id', user.id)
          .maybeSingle();
    } catch (_) {
      // Tanpa internet saat membuka aplikasi: tetap masuk, nama dari email.
    }

    final accountEmail = user.email ?? '';
    final profileName = (profile?['name'] as String?)?.trim() ?? '';
    return UserAccount(
      name: profileName.isNotEmpty
          ? profileName
          : accountEmail.split('@').first,
      email: accountEmail,
      role: profile?['role'] as String? ?? 'Anggota',
      token: accessToken,
    );
  }

  @override
  Future<void> logout() => _client.auth.signOut();

  // ---------------------------------------------------------------------------
  // Monitoring
  // ---------------------------------------------------------------------------

  @override
  Future<List<SubsystemStatus>> fetchSubsystems() async {
    final rows = await _client
        .from('subsystems')
        .select('type, title, is_online, has_alert, metrics, last_seen_at');

    final now = DateTime.now();
    final result = [
      for (final row in rows)
        if (_subsystemFromDb(row['type'] as String) case final type?)
          SubsystemStatus(
            type: type,
            title: row['title'] as String,
            isOnline: isFreshOnline(
              dbOnline: row['is_online'] as bool,
              lastSeenAt: row['last_seen_at'] is String
                  ? DateTime.tryParse(row['last_seen_at'] as String)
                  : null,
              now: now,
            ),
            hasAlert: row['has_alert'] as bool,
            metrics: [
              for (final m
                  in (row['metrics'] as List).cast<Map<String, dynamic>>())
                Metric(
                  label: m['label'] as String,
                  value: m['value'] as String,
                  unit: m['unit'] as String? ?? '',
                ),
            ],
          ),
    ];
    result.sort((a, b) => a.type.index.compareTo(b.type.index));
    return result;
  }

  @override
  Future<List<SensorSeries>> fetchHistory(
    SubsystemType type,
    HistoryPeriod period,
  ) async {
    final subsystem = _subsystemToDb(type);
    final params = <String, Object>{
      'p_subsystem': subsystem,
      'p_days': period.days,
    };
    final since = DateTime.now().toUtc().subtract(Duration(days: period.days));

    // Grafik memakai rata-rata per bucket; statistik dan pengukuran terakhir
    // memakai data mentah pada rentang yang sama agar angkanya sesuai sensor.
    final (
      rows,
      statRows as List<dynamic>,
      recentRows,
    ) = await (
      _getHistory(params),
      _client.rpc('get_history_stats', params: params),
      // shortcut: 20 baris cukup untuk 5 per parameter selama tiap subsistem
      // punya ≤4 parameter yang dicatat bersamaan; naikkan bila lebih.
      _client
          .from('sensor_readings')
          .select('parameter_name, value, recorded_at')
          .eq('subsystem', subsystem)
          .gte('recorded_at', since.toIso8601String())
          .order('recorded_at', ascending: false)
          .limit(20),
    ).wait;

    final simulated = <String, int>{
      for (final r in statRows.cast<Map<String, dynamic>>())
        r['parameter_name'] as String:
            (r['simulated_count'] as num?)?.toInt() ?? 0,
    };
    final thresholds = <String, double>{
      for (final r in statRows.cast<Map<String, dynamic>>())
        if (r['alert_above'] case final num t)
          r['parameter_name'] as String: t.toDouble(),
    };
    final stats = <String, SeriesStats>{
      for (final r in statRows.cast<Map<String, dynamic>>())
        r['parameter_name'] as String: (
          count: (r['sample_count'] as num).toInt(),
          average: (r['avg_value'] as num).toDouble(),
          min: (r['min_value'] as num).toDouble(),
          max: (r['max_value'] as num).toDouble(),
          latest: DateTime.parse(r['last_at'] as String).toLocal(),
        ),
    };
    final recent = <String, List<HistoryPoint>>{};
    for (final r in recentRows) {
      recent
          .putIfAbsent(r['parameter_name'] as String, () => [])
          .add(
            HistoryPoint(
              timestamp: DateTime.parse(r['recorded_at'] as String).toLocal(),
              value: (r['value'] as num).toDouble(),
            ),
          );
    }

    // Baris sudah terurut per parameter lalu waktu; kelompokkan per parameter.
    final grouped = <String, ({String unit, List<HistoryPoint> points})>{};
    for (final row in rows.cast<Map<String, dynamic>>()) {
      final name = row['parameter_name'] as String;
      final series = grouped.putIfAbsent(
        name,
        () => (unit: row['unit'] as String, points: <HistoryPoint>[]),
      );
      series.points.add(
        HistoryPoint(
          timestamp: DateTime.parse(row['bucket'] as String).toLocal(),
          value: (row['value'] as num).toDouble(),
          min: (row['min_value'] as num?)?.toDouble(),
          max: (row['max_value'] as num?)?.toDouble(),
        ),
      );
    }

    return [
      for (final entry in grouped.entries)
        SensorSeries(
          parameterName: entry.key,
          unit: entry.value.unit,
          points: entry.value.points,
          stats: stats[entry.key],
          recent: recent[entry.key] ?? const [],
          alertThreshold: thresholds[entry.key],
          simulatedCount: simulated[entry.key] ?? 0,
        ),
    ];
  }

  /// Batas bucket mengikuti tengah malam waktu lokal HP, bukan UTC. Database
  /// yang belum menjalankan migrasi 20261216 belum mengenal parameter zona
  /// waktu (PostgREST PGRST202): panggil ulang tanpa parameter itu.
  Future<List<dynamic>> _getHistory(Map<String, Object> params) async {
    try {
      return await _client.rpc(
            'get_history',
            params: {
              ...params,
              'p_utc_offset_minutes': DateTime.now().timeZoneOffset.inMinutes,
            },
          )
          as List<dynamic>;
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST202') rethrow;
      return await _client.rpc('get_history', params: params) as List<dynamic>;
    }
  }

  // ---------------------------------------------------------------------------
  // Controlling
  // ---------------------------------------------------------------------------

  @override
  Future<List<ControllableDevice>> fetchControllableDevices() async {
    final rows = await _client.from('devices').select(_deviceColumns);
    final devices = [for (final row in rows) ?_deviceFromRow(row)];
    devices.sort((a, b) => a.id.index.compareTo(b.id.index));
    return devices;
  }

  @override
  Future<List<ControlLog>> fetchControlLogs() async {
    final rows = await _client
        .from('control_logs')
        .select()
        .order('created_at', ascending: false)
        .limit(50);

    return [
      for (final row in rows)
        ControlLog(
          id: row['id'] as String,
          deviceName: row['device_name'] as String,
          commandLabel: row['command_label'] as String,
          timestamp: DateTime.parse(row['created_at'] as String).toLocal(),
          status: _commandStatusFromDb(row['status'] as String),
          actor: row['actor'] as String,
        ),
    ];
  }

  /// Menulis perintah ke `device_commands`, lalu menunggu bridge mengubah
  /// statusnya menjadi `success` (ack dari ESP32) atau `failed`.
  @override
  Future<ControllableDevice> sendDeviceCommand({
    required ControlDeviceId deviceId,
    bool? targetActive,
    bool? targetAutoMode,
    void Function()? onAccepted,
  }) async {
    final dbId = _deviceToDb(deviceId);
    final String commandId;
    try {
      final inserted = await _client
          .from('device_commands')
          .insert({
            'device_id': dbId,
            'target_active': ?targetActive,
            'target_auto_mode': ?targetAutoMode,
            'actor': 'Mobile App',
          })
          .select('id')
          .single();
      commandId = inserted['id'] as String;
    } catch (_) {
      throw const CommandFailure(
        CommandFailureKind.unreachable,
        'Perintah tidak sampai ke server. Periksa koneksi internet.',
      );
    }
    onAccepted?.call();

    final deadline = DateTime.now().add(_commandTimeout);
    while (DateTime.now().isBefore(deadline)) {
      await Future.delayed(_pollInterval);
      final Map<String, dynamic> command;
      try {
        command = await _client
            .from('device_commands')
            .select('status, error')
            .eq('id', commandId)
            .single();
      } catch (_) {
        // Perintah sudah tersimpan; bridge mungkin tetap mengirimnya.
        throw const CommandFailure(
          CommandFailureKind.unconfirmed,
          'Koneksi terputus saat menunggu perangkat. Periksa status perangkat '
          'sebelum mengulang.',
        );
      }

      switch (command['status']) {
        case 'success':
          final row = await _client
              .from('devices')
              .select(_deviceColumns)
              .eq('id', dbId)
              .single();
          return _deviceFromRow(row)!;
        case 'failed':
          throw CommandFailure.fromBridgeError(command['error'] as String?);
      }
    }
    // Bridge menandai gagal setelah 10 detik; tanpa itu, bridge ikut mati.
    throw const CommandFailure(
      CommandFailureKind.timeout,
      'Perangkat dan bridge tidak merespons.',
    );
  }

  // ---------------------------------------------------------------------------
  // Notifikasi
  // ---------------------------------------------------------------------------

  @override
  Future<List<AppNotification>> fetchNotifications() async {
    final rows = await _client
        .from('notifications')
        .select('id, title, message, subsystem, severity, is_read, created_at')
        .order('created_at', ascending: false)
        .limit(100);

    return [
      for (final row in rows)
        if (_subsystemFromDb(row['subsystem'] as String) case final type?)
          AppNotification(
            id: row['id'] as String,
            title: row['title'] as String,
            message: row['message'] as String,
            subsystemType: type,
            severity: NotificationSeverity.values.firstWhere(
              (s) => s.name == row['severity'],
              orElse: () => NotificationSeverity.info,
            ),
            timestamp: DateTime.parse(row['created_at'] as String).toLocal(),
            isRead: row['is_read'] as bool,
          ),
    ];
  }

  @override
  Future<void> markNotificationRead(String notificationId) async {
    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('id', notificationId);
  }

  @override
  Future<void> markAllNotificationsRead() async {
    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('is_read', false);
  }

  @override
  Future<void> markNotificationsUnread(Set<String> notificationIds) async {
    if (notificationIds.isEmpty) return;
    await _client
        .from('notifications')
        .update({'is_read': false})
        .inFilter('id', notificationIds.toList());
  }

  // ---------------------------------------------------------------------------
  // Pemetaan nilai database <-> enum Dart
  // ---------------------------------------------------------------------------

  static const _deviceColumns =
      'id, name, is_auto_mode, automation_rule, is_active, active_label, '
      'inactive_label, action_on_label, action_off_label, '
      'requires_confirmation, subsystems(title)';

  static const _subsystemNames = {
    SubsystemType.parking: 'parking',
    SubsystemType.laundryLight: 'laundry_light',
    SubsystemType.safety: 'safety',
    SubsystemType.energy: 'energy',
  };

  static const _deviceNames = {
    ControlDeviceId.parkingGate: 'parking_gate',
    ControlDeviceId.clothesline: 'clothesline',
    ControlDeviceId.houseLamp: 'house_lamp',
    ControlDeviceId.safetyAlarm: 'safety_alarm',
  };

  static String _subsystemToDb(SubsystemType type) => _subsystemNames[type]!;

  static SubsystemType? _subsystemFromDb(String value) {
    for (final entry in _subsystemNames.entries) {
      if (entry.value == value) return entry.key;
    }
    return null;
  }

  static String _deviceToDb(ControlDeviceId id) => _deviceNames[id]!;

  static ControlDeviceId? _deviceFromDb(String value) {
    for (final entry in _deviceNames.entries) {
      if (entry.value == value) return entry.key;
    }
    return null;
  }

  static CommandExecutionStatus _commandStatusFromDb(String value) =>
      switch (value) {
        'success' => CommandExecutionStatus.success,
        'failed' => CommandExecutionStatus.failed,
        _ => CommandExecutionStatus.sending,
      };

  static ControllableDevice? _deviceFromRow(Map<String, dynamic> row) {
    final id = _deviceFromDb(row['id'] as String);
    if (id == null) return null;
    final subsystem = row['subsystems'] as Map<String, dynamic>?;
    return ControllableDevice(
      id: id,
      name: row['name'] as String,
      subsystemTitle: subsystem?['title'] as String? ?? '',
      isAutoMode: row['is_auto_mode'] as bool,
      automationRule: row['automation_rule'] as String,
      isActive: row['is_active'] as bool,
      activeLabel: row['active_label'] as String,
      inactiveLabel: row['inactive_label'] as String,
      actionOnLabel: row['action_on_label'] as String,
      actionOffLabel: row['action_off_label'] as String,
      requiresConfirmation: row['requires_confirmation'] as bool,
    );
  }

  static String _authMessage(AuthException e) {
    final message = e.message.toLowerCase();
    if (message.contains('invalid login credentials')) {
      return 'Email atau password salah.';
    }
    if (message.contains('email not confirmed')) {
      return 'Email belum dikonfirmasi. Cek kotak masuk email Anda.';
    }
    if (message.contains('network') || message.contains('socket')) {
      return 'Tidak dapat terhubung ke server. Periksa koneksi internet.';
    }
    return e.message;
  }
}

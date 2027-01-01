import 'dart:math';

import '../models/app_notification.dart';
import '../models/auth_session.dart';
import '../models/device_control.dart';
import '../models/sensor_history.dart';
import '../models/subsystem_status.dart';
import 'smart_house_service.dart';

/// Data palsu agar UI bisa dibuat sebelum hardware & backend siap.
/// Semua penyimpanan memakai lazy getter (`??=`) agar tetap aman saat Hot Reload.
class MockSmartHouseService implements SmartHouseService {
  /// Meniru gas_alert_ppm() di database.
  static const _gasAlertPpm = 230;

  final _random = Random();

  Map<ControlDeviceId, ControllableDevice>? _devicesStore;
  List<ControlLog>? _logsStore;
  List<AppNotification>? _notificationsStore;
  Map<String, DateTime>? _lastAlertAtStore;
  _MockSensors? _sensorsStore;

  Map<String, DateTime> get _lastAlertAt => _lastAlertAtStore ??= {};
  _MockSensors get _sensors => _sensorsStore ??= _MockSensors();

  Map<ControlDeviceId, ControllableDevice> get _devices =>
      _devicesStore ??= {
        ControlDeviceId.parkingGate: const ControllableDevice(
          id: ControlDeviceId.parkingGate,
          name: 'Palang Parkir',
          subsystemTitle: 'Parkiran',
          isAutoMode: true,
          automationRule: 'Buka otomatis saat sensor mendeteksi kendaraan masuk',
          isActive: false,
          activeLabel: 'Terbuka',
          inactiveLabel: 'Tertutup',
          actionOnLabel: 'Buka Palang',
          actionOffLabel: 'Tutup Palang',
          requiresConfirmation: true,
        ),
        ControlDeviceId.clothesline: const ControllableDevice(
          id: ControlDeviceId.clothesline,
          name: 'Jemuran Pakaian',
          subsystemTitle: 'Jemuran & Lampu',
          isAutoMode: true,
          automationRule: 'Masuk otomatis saat sensor mendeteksi hujan',
          isActive: true,
          activeLabel: 'Keluar',
          inactiveLabel: 'Masuk',
          actionOnLabel: 'Keluarkan',
          actionOffLabel: 'Masukkan',
        ),
        ControlDeviceId.houseLamp: const ControllableDevice(
          id: ControlDeviceId.houseLamp,
          name: 'Lampu LED Rumah',
          subsystemTitle: 'Jemuran & Lampu',
          isAutoMode: false,
          automationRule: 'Menyala otomatis saat kondisi sekitar gelap / malam',
          isActive: true,
          activeLabel: 'ON',
          inactiveLabel: 'OFF',
          actionOnLabel: 'Nyalakan',
          actionOffLabel: 'Matikan',
        ),
        ControlDeviceId.safetyAlarm: const ControllableDevice(
          id: ControlDeviceId.safetyAlarm,
          name: 'Alarm Darurat',
          subsystemTitle: 'Keamanan',
          isAutoMode: true,
          automationRule:
              'Sirine aktif otomatis saat gas > 230 ppm atau ada api',
          isActive: false,
          activeLabel: 'ON',
          inactiveLabel: 'OFF',
          actionOnLabel: 'Uji Sirine',
          actionOffLabel: 'Reset Alarm',
          requiresConfirmation: true,
        ),
      };

  List<ControlLog> get _logs =>
      _logsStore ??= [
        ControlLog(
          id: 'log-1',
          deviceName: 'Jemuran Pakaian',
          commandLabel: 'Keluarkan (Otomatis)',
          timestamp: DateTime.now().subtract(const Duration(minutes: 25)),
          status: CommandExecutionStatus.success,
          actor: 'Otomatisasi Sistem',
        ),
        ControlLog(
          id: 'log-2',
          deviceName: 'Lampu LED Rumah',
          commandLabel: 'Nyalakan',
          timestamp: DateTime.now().subtract(const Duration(minutes: 10)),
          status: CommandExecutionStatus.success,
          actor: 'Mobile App',
        ),
      ];

  List<AppNotification> get _notifications =>
      _notificationsStore ??= [
        AppNotification(
          id: 'notif-init-1',
          title: 'Baterai Cadangan Menurun',
          message: 'Kapasitas baterai sempat turun ke 66% sebelum pengisian surya.',
          subsystemType: SubsystemType.energy,
          severity: NotificationSeverity.warning,
          timestamp: DateTime.now().subtract(const Duration(minutes: 18)),
          isRead: false,
        ),
        AppNotification(
          id: 'notif-init-2',
          title: 'Jemuran Keluar Otomatis',
          message: 'Cuaca cerah terdeteksi, servo mengeluarkan jemuran.',
          subsystemType: SubsystemType.laundryLight,
          severity: NotificationSeverity.info,
          timestamp: DateTime.now().subtract(const Duration(minutes: 25)),
          isRead: true,
        ),
      ];

  @override
  Future<UserAccount> login({
    required String email,
    required String password,
  }) async {
    await Future.delayed(const Duration(milliseconds: 500));

    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      throw Exception('Format email tidak valid.');
    }
    if (password.length < 6) {
      throw Exception('Password minimal 6 karakter.');
    }

    return UserAccount(
      name: cleanEmail == 'admin@smarthouse.id'
          ? 'Handhika Adhitya'
          : cleanEmail.split('@').first,
      email: cleanEmail,
      role: 'Admin Kelompok 4',
      token: 'mock-jwt-token-${DateTime.now().millisecondsSinceEpoch}',
    );
  }

  /// Data dummy tidak menyimpan sesi: setiap kali dibuka mulai dari Login.
  @override
  Future<UserAccount?> restoreSession() async => null;

  @override
  Future<void> logout() async {
    await Future.delayed(const Duration(milliseconds: 200));
  }

  @override
  Future<List<SubsystemStatus>> fetchSubsystems() async {
    await Future.delayed(const Duration(milliseconds: 500));

    // Nilai berlanjut dari polling sebelumnya (seperti sensor), bukan acak baru.
    final s = _sensors..step(_random);
    final gas = s.gas.round(); // ppm
    final battery = s.battery.round(); // %
    final energyOnline = s.energyOnline;

    // Histeresis & notifikasi saat transisi, sama dengan trigger database.
    final wasGasHigh = s.gasHigh;
    final wasBatteryLow = s.batteryLow;
    final wasEnergyOnline = s.lastEnergyOnline;
    s.gasHigh = gas > _gasAlertPpm || (wasGasHigh && gas >= _gasAlertPpm - 10);
    s.batteryLow = battery < 68 || (wasBatteryLow && battery < 70);
    s.lastEnergyOnline = energyOnline;

    final gate = _devices[ControlDeviceId.parkingGate]!;
    final clothesline = _devices[ControlDeviceId.clothesline]!;
    final lamp = _devices[ControlDeviceId.houseLamp]!;
    final alarm = _devices[ControlDeviceId.safetyAlarm]!;

    // Catat notifikasi otomatis bila terdeteksi kondisi bahaya/gangguan baru.
    if (s.gasHigh && !wasGasHigh) {
      _pushAlertWithCooldown(
        key: 'high_gas',
        title: 'Kadar gas tinggi',
        message:
            'Sensor keamanan membaca kadar gas $gas ppm (> $_gasAlertPpm ppm).',
        subsystemType: SubsystemType.safety,
        severity: NotificationSeverity.critical,
      );
    }
    if (s.batteryLow && !wasBatteryLow) {
      _pushAlertWithCooldown(
        key: 'low_battery',
        title: 'Kapasitas Baterai Rendah',
        message: 'Baterai sistem berada di $battery%. Periksa pengisian panel surya.',
        subsystemType: SubsystemType.energy,
        severity: NotificationSeverity.warning,
      );
    }
    if (!energyOnline && wasEnergyOnline) {
      _pushAlertWithCooldown(
        key: 'energy_offline',
        title: 'Subsistem Energi Offline',
        message: 'Perangkat pemantau panel surya tidak merespons koneksi.',
        subsystemType: SubsystemType.energy,
        severity: NotificationSeverity.warning,
      );
    }
    if (energyOnline && !wasEnergyOnline) {
      _pushAlertWithCooldown(
        key: 'energy_online',
        title: 'Subsistem Energi Kembali Online',
        message: 'Perangkat pemantau panel surya kembali terhubung.',
        subsystemType: SubsystemType.energy,
        severity: NotificationSeverity.info,
      );
    }

    return [
      SubsystemStatus(
        type: SubsystemType.parking,
        title: 'Parkiran',
        isOnline: true,
        hasAlert: false,
        metrics: [
          const Metric(label: 'Slot', value: '1/2', unit: 'terisi'),
          Metric(label: 'Palang', value: gate.currentStateLabel),
        ],
      ),
      SubsystemStatus(
        type: SubsystemType.laundryLight,
        title: 'Jemuran & Lampu',
        isOnline: true,
        hasAlert: false,
        metrics: [
          Metric(
            label: 'Suhu',
            value: s.temperature.toStringAsFixed(1),
            unit: '°C',
          ),
          Metric(
            label: 'Kelembapan',
            value: s.humidity.round().toString(),
            unit: '%',
          ),
          Metric(label: 'Jemuran', value: clothesline.currentStateLabel),
          Metric(label: 'Lampu', value: lamp.currentStateLabel),
        ],
      ),
      SubsystemStatus(
        type: SubsystemType.safety,
        title: 'Keamanan',
        isOnline: true,
        hasAlert: s.gasHigh || alarm.isActive,
        metrics: [
          Metric(label: 'Gas', value: '$gas', unit: 'ppm'),
          const Metric(label: 'Api', value: 'Tidak ada'),
          Metric(label: 'Alarm', value: alarm.currentStateLabel),
        ],
      ),
      SubsystemStatus(
        type: SubsystemType.energy,
        title: 'Energi',
        isOnline: energyOnline,
        hasAlert: s.batteryLow,
        metrics: [
          Metric(label: 'Baterai', value: '$battery', unit: '%'),
          Metric(
            label: 'Tegangan panel',
            value: s.solarVoltage.toStringAsFixed(1),
            unit: 'V',
          ),
          Metric(
            label: 'Panel surya',
            value: s.solarVoltage > 12 ? 'Mengisi' : 'Tidak mengisi',
          ),
        ],
      ),
    ];
  }

  @override
  Future<List<SensorSeries>> fetchHistory(
    SubsystemType type,
    HistoryPeriod period,
  ) async {
    await Future.delayed(const Duration(milliseconds: 400));

    return switch (type) {
      SubsystemType.parking => [
          _generateSeries(
            name: 'Slot Terisi',
            unit: 'mobil',
            period: period,
            minVal: 0,
            maxVal: 2,
            decimals: 0,
            seed: 10 + period.days,
          ),
        ],
      SubsystemType.laundryLight => [
          _generateSeries(
            name: 'Suhu Udara',
            unit: '°C',
            period: period,
            minVal: 25.5,
            maxVal: 32.5,
            seed: 20 + period.days,
          ),
          _generateSeries(
            name: 'Kelembapan Udara',
            unit: '%',
            period: period,
            minVal: 55,
            maxVal: 82,
            seed: 30 + period.days,
          ),
        ],
      SubsystemType.safety => [
          _generateSeries(
            name: 'Kadar Gas',
            unit: 'ppm',
            period: period,
            minVal: 145,
            maxVal: 245,
            seed: 40 + period.days,
            alertThreshold: _gasAlertPpm.toDouble(),
          ),
        ],
      SubsystemType.energy => [
          _generateSeries(
            name: 'Kapasitas Baterai',
            unit: '%',
            period: period,
            minVal: 58,
            maxVal: 98,
            seed: 50 + period.days,
          ),
          _generateSeries(
            name: 'Tegangan Panel Surya',
            unit: 'V',
            period: period,
            minVal: 11.4,
            maxVal: 14.1,
            seed: 60 + period.days,
          ),
        ],
    };
  }

  @override
  Future<List<ControllableDevice>> fetchControllableDevices() async {
    await Future.delayed(const Duration(milliseconds: 300));
    return _devices.values.toList(growable: false);
  }

  @override
  Future<List<ControlLog>> fetchControlLogs() async {
    await Future.delayed(const Duration(milliseconds: 200));
    return List<ControlLog>.unmodifiable(_logs.reversed);
  }

  @override
  Future<ControllableDevice> sendDeviceCommand({
    required ControlDeviceId deviceId,
    bool? targetActive,
    bool? targetAutoMode,
    void Function()? onAccepted,
  }) async {
    await Future.delayed(const Duration(milliseconds: 150));
    onAccepted?.call();
    await Future.delayed(const Duration(milliseconds: 350));

    final current = _devices[deviceId]!;
    final updated = current.copyWith(
      isActive: targetActive ?? current.isActive,
      isAutoMode: targetAutoMode ??
          (targetActive != null ? false : current.isAutoMode),
    );
    _devices[deviceId] = updated;

    final String commandText;
    if (targetActive != null) {
      commandText = targetActive
          ? updated.actionOnLabel
          : updated.actionOffLabel;
    } else {
      commandText = (targetAutoMode ?? updated.isAutoMode)
          ? 'Aktifkan Mode Otomatis'
          : 'Ubah ke Mode Manual';
    }

    _logs.add(
      ControlLog(
        id: 'log-${DateTime.now().millisecondsSinceEpoch}',
        deviceName: updated.name,
        commandLabel: commandText,
        timestamp: DateTime.now(),
        status: CommandExecutionStatus.success,
        actor: 'Mobile App',
      ),
    );

    if (deviceId == ControlDeviceId.safetyAlarm && targetActive == true) {
      _notifications.insert(
        0,
        AppNotification(
          id: 'notif-${DateTime.now().millisecondsSinceEpoch}',
          title: 'Sirine Alarm Darurat Aktif',
          message: 'Sirine keamanan diaktifkan secara manual melalui aplikasi.',
          subsystemType: SubsystemType.safety,
          severity: NotificationSeverity.critical,
          timestamp: DateTime.now(),
        ),
      );
    }

    return updated;
  }

  @override
  Future<List<AppNotification>> fetchNotifications() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return List<AppNotification>.unmodifiable(_notifications);
  }

  @override
  Future<void> markNotificationRead(String notificationId) async {
    for (var i = 0; i < _notifications.length; i++) {
      if (_notifications[i].id == notificationId) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
        break;
      }
    }
  }

  @override
  Future<void> markAllNotificationsRead() async {
    for (var i = 0; i < _notifications.length; i++) {
      if (!_notifications[i].isRead) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
      }
    }
  }

  @override
  Future<void> markNotificationsUnread(Set<String> notificationIds) async {
    for (var i = 0; i < _notifications.length; i++) {
      if (notificationIds.contains(_notifications[i].id)) {
        _notifications[i] = _notifications[i].copyWith(isRead: false);
      }
    }
  }

  /// Mencegah spam notifikasi serupa dengan jeda minimal 30 detik.
  void _pushAlertWithCooldown({
    required String key,
    required String title,
    required String message,
    required SubsystemType subsystemType,
    required NotificationSeverity severity,
  }) {
    final now = DateTime.now();
    final last = _lastAlertAt[key];
    if (last != null && now.difference(last).inSeconds < 30) {
      return;
    }
    _lastAlertAt[key] = now;
    _notifications.insert(
      0,
      AppNotification(
        id: 'notif-${now.millisecondsSinceEpoch}-$key',
        title: title,
        message: message,
        subsystemType: subsystemType,
        severity: severity,
        timestamp: now,
      ),
    );
  }

  SensorSeries _generateSeries({
    required String name,
    required String unit,
    required HistoryPeriod period,
    required double minVal,
    required double maxVal,
    required int seed,
    int decimals = 1,
    double? alertThreshold,
  }) {
    final rng = Random(seed);
    final now = DateTime.now();
    // Sama dengan get_history: 60 bucket selebar period.bucketMinutes, supaya
    // grafik tidak memutus garis di antara titik (jeda > 2 bucket).
    const sampleCount = 60;
    final stepMinutes = period.bucketMinutes;

    final points = List<HistoryPoint>.generate(sampleCount, (i) {
      final time = now.subtract(
        Duration(minutes: (sampleCount - 1 - i) * stepMinutes),
      );
      double round(double v) => double.parse(v.toStringAsFixed(decimals));
      final raw = minVal + rng.nextDouble() * (maxVal - minVal);
      // Rentang di dalam bucket, seperti min/maks dari get_history.
      final spread = (maxVal - minVal) * 0.15;
      return HistoryPoint(
        timestamp: time,
        value: round(raw),
        min: round(max(minVal, raw - rng.nextDouble() * spread)),
        max: round(min(maxVal, raw + rng.nextDouble() * spread)),
      );
    });

    return SensorSeries(
      parameterName: name,
      unit: unit,
      points: points,
      alertThreshold: alertThreshold,
      // Seluruh data mock adalah data demo.
      simulatedCount: points.length,
    );
  }
}

/// Kondisi sensor mock yang berjalan perlahan antar-polling (random walk).
class _MockSensors {
  double gas = 175;
  int gasLeakPolls = 0;
  double battery = 85;
  double solarVoltage = 12.6;
  double temperature = 28;
  double humidity = 65;
  bool energyOnline = true;

  bool gasHigh = false;
  bool batteryLow = false;
  bool lastEnergyOnline = true;

  void step(Random r) {
    double walk(double v, double step, double lo, double hi) =>
        (v + (r.nextDouble() * 2 - 1) * step).clamp(lo, hi).toDouble();

    // Sesekali kebocoran gas bertahan beberapa polling, seperti simulator.
    if (gasLeakPolls == 0 && r.nextDouble() < 0.02) gasLeakPolls = 6;
    if (gasLeakPolls > 0) {
      gasLeakPolls--;
      gas = 240 + r.nextDouble() * 15;
    } else {
      gas = walk(gas.clamp(140, 210).toDouble(), 6, 140, 220);
    }
    solarVoltage = walk(solarVoltage, 0.2, 11, 14.5);
    battery = walk(battery + (solarVoltage > 12 ? 0.2 : -0.2), 1, 55, 100);
    temperature = walk(temperature, 0.3, 24, 34);
    humidity = walk(humidity, 2, 40, 95);
    // Offline jarang dan bertahan beberapa polling, bukan acak tiap polling.
    energyOnline = energyOnline ? r.nextDouble() >= 0.01 : r.nextDouble() < 0.3;
  }
}

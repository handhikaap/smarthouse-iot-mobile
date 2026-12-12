/// Identitas empat aktuator utama yang dapat dikendalikan pada Smart House 1.
enum ControlDeviceId { parkingGate, clothesline, houseLamp, safetyAlarm }

/// Status eksekusi perintah controlling sesuai ketentuan modul.
enum CommandExecutionStatus {
  sending('Mengirim'),
  success('Berhasil'),
  failed('Gagal');

  final String label;
  const CommandExecutionStatus(this.label);
}

/// Representasi satu perangkat/aktuator yang bisa dikontrol dari aplikasi.
class ControllableDevice {
  final ControlDeviceId id;
  final String name;
  final String subsystemTitle;
  final bool isAutoMode;
  final String automationRule;
  final bool isActive;
  final String activeLabel;
  final String inactiveLabel;
  final String actionOnLabel;
  final String actionOffLabel;

  /// Jika true, aplikasi meminta konfirmasi keselamatan sebelum perintah dikirim.
  final bool requiresConfirmation;

  const ControllableDevice({
    required this.id,
    required this.name,
    required this.subsystemTitle,
    required this.isAutoMode,
    required this.automationRule,
    required this.isActive,
    required this.activeLabel,
    required this.inactiveLabel,
    required this.actionOnLabel,
    required this.actionOffLabel,
    this.requiresConfirmation = false,
  });

  String get currentStateLabel => isActive ? activeLabel : inactiveLabel;

  ControllableDevice copyWith({bool? isAutoMode, bool? isActive}) {
    return ControllableDevice(
      id: id,
      name: name,
      subsystemTitle: subsystemTitle,
      isAutoMode: isAutoMode ?? this.isAutoMode,
      automationRule: automationRule,
      isActive: isActive ?? this.isActive,
      activeLabel: activeLabel,
      inactiveLabel: inactiveLabel,
      actionOnLabel: actionOnLabel,
      actionOffLabel: actionOffLabel,
      requiresConfirmation: requiresConfirmation,
    );
  }
}

/// Satu catatan pada daftar Riwayat Controlling.
class ControlLog {
  final String id;
  final String deviceName;
  final String commandLabel;
  final DateTime timestamp;
  final CommandExecutionStatus status;
  final String actor;

  const ControlLog({
    required this.id,
    required this.deviceName,
    required this.commandLabel,
    required this.timestamp,
    required this.status,
    required this.actor,
  });
}

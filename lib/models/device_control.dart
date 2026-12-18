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

/// Tahap perintah yang sedang berjalan, untuk ditampilkan di kartu perangkat.
/// Status fisik perangkat tidak pernah ikut berubah sebelum perangkat
/// mengonfirmasi; tahap ini hanya memberi tahu perintah sedang di mana.
enum CommandPhase {
  /// Perintah sedang ditulis ke server.
  sending('Mengirim perintah ke server'),

  /// Server menerima perintah; menunggu ack dari ESP32 lewat bridge MQTT.
  awaitingDevice('Menunggu konfirmasi perangkat');

  final String label;
  const CommandPhase(this.label);
}

/// Jenis kegagalan perintah. Dibedakan agar pengguna tahu apakah perintah
/// mungkin sudah dijalankan perangkat atau pasti tidak.
enum CommandFailureKind {
  /// Tidak sampai ke perangkat (internet, server, atau broker MQTT putus).
  unreachable('Tidak terkirim'),

  /// Terkirim, tetapi perangkat tidak menjawab dalam batas waktu.
  timeout('Tidak ada respons'),

  /// Perangkat menjawab dan menolak perintah.
  rejected('Ditolak perangkat'),

  /// Koneksi putus saat menunggu jawaban: hasil di perangkat tidak diketahui.
  unconfirmed('Belum terkonfirmasi'),

  /// Perintah sebelumnya untuk perangkat ini masih berjalan.
  busy('Masih diproses');

  final String label;
  const CommandFailureKind(this.label);
}

class CommandFailure implements Exception {
  final CommandFailureKind kind;
  final String message;

  const CommandFailure(this.kind, this.message);

  /// Memetakan kolom `device_commands.error` yang ditulis bridge
  /// (lihat `failCommand` dan `handleAck` di backend/bridge/src/index.ts).
  factory CommandFailure.fromBridgeError(String? error) {
    final text = (error == null || error.trim().isEmpty)
        ? 'Perintah gagal.'
        : error.trim();
    final lower = text.toLowerCase();
    if (lower.contains('tidak merespons') || lower.contains('kedaluwarsa')) {
      return CommandFailure(CommandFailureKind.timeout, text);
    }
    if (lower.contains('broker') || lower.contains('mqtt')) {
      return CommandFailure(CommandFailureKind.unreachable, text);
    }
    return CommandFailure(CommandFailureKind.rejected, text);
  }

  @override
  String toString() => '${kind.label}: $message';
}

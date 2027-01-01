import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/app_notification.dart';
import '../models/subsystem_status.dart';
import 'status_chip.dart';

/// Kartu notifikasi. Lampu menyala sesuai tingkat keparahan selama belum
/// dibaca, lalu padam (berongga) setelah dibaca.
class NotificationTile extends StatelessWidget {
  final AppNotification notification;
  final VoidCallback onTap;

  const NotificationTile({
    super.key,
    required this.notification,
    required this.onTap,
  });

  LampTone get _tone {
    if (notification.isRead) return LampTone.off;
    return switch (notification.severity) {
      NotificationSeverity.critical => LampTone.alert,
      NotificationSeverity.warning => LampTone.pending,
      NotificationSeverity.info => LampTone.on,
    };
  }

  /// Tingkat keparahan juga ditulis, tidak hanya lewat warna lampu.
  String get _severityLabel => switch (notification.severity) {
    NotificationSeverity.critical => 'Kritis',
    NotificationSeverity.warning => 'Peringatan',
    NotificationSeverity.info => 'Info',
  };

  String get _subsystemLabel => switch (notification.subsystemType) {
    SubsystemType.parking => 'Parkiran',
    SubsystemType.laundryLight => 'Jemuran & Lampu',
    SubsystemType.safety => 'Keamanan',
    SubsystemType.energy => 'Energi',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    final unread = !notification.isRead;

    // Satu kalimat untuk pembaca layar: judul, pesan, keparahan, waktu.
    return MergeSemantics(
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: IndicatorLamp(tone: _tone),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        notification.title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: unread ? c.textPrimary : c.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        notification.message,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: c.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '$_severityLabel · $_subsystemLabel · '
                        '${relativeTime(notification.timestamp, DateTime.now())}',
                        style: TextStyle(
                          fontSize: 12,
                          color: c.textMuted,
                          fontFeatures: tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                // Sama dengan kartu subsistem: kartu ini membuka halaman detail.
                Icon(Icons.chevron_right_rounded, size: 20, color: c.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Waktu peringatan yang cepat dibaca: "baru saja", "5 menit lalu",
/// "3 jam lalu" (hari yang sama), "kemarin 23:10", lalu tanggal lengkap.
/// Daftar diperbarui tiap 5 detik, jadi teks ini ikut maju sendiri.
String relativeTime(DateTime t, DateTime now) {
  String two(int n) => n.toString().padLeft(2, '0');
  final clock = '${two(t.hour)}:${two(t.minute)}';
  final diff = now.difference(t);
  // Negatif = jam HP sedikit di belakang server.
  if (diff.inMinutes < 1) return 'baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(t.year, t.month, t.day);
  if (day == today) return '${diff.inHours} jam lalu';
  if (day == today.subtract(const Duration(days: 1))) return 'kemarin $clock';
  return '${two(t.day)}/${two(t.month)} $clock';
}

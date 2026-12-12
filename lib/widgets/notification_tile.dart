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

    return Card(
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
                      '$_subsystemLabel · ${_formatTime(notification.timestamp)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: c.textMuted,
                        fontFeatures: tabularFigures,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)} '
        '${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
  }
}

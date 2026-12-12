import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/app_notification.dart';
import '../models/subsystem_status.dart';

/// Kartu notifikasi dengan garis aksen kiri dan badge tingkat keparahan.
class NotificationTile extends StatelessWidget {
  final AppNotification notification;
  final VoidCallback onTap;

  const NotificationTile({
    super.key,
    required this.notification,
    required this.onTap,
  });

  Color get _severityColor => switch (notification.severity) {
        NotificationSeverity.critical => AppTheme.danger,
        NotificationSeverity.warning => AppTheme.warning,
        NotificationSeverity.info => AppTheme.primary,
      };

  IconData get _severityIcon => switch (notification.severity) {
        NotificationSeverity.critical => Icons.crisis_alert_rounded,
        NotificationSeverity.warning => Icons.warning_amber_rounded,
        NotificationSeverity.info => Icons.info_outline_rounded,
      };

  String get _subsystemLabel => switch (notification.subsystemType) {
        SubsystemType.parking => 'Parkiran',
        SubsystemType.laundryLight => 'Jemuran & Lampu',
        SubsystemType.safety => 'Keamanan',
        SubsystemType.energy => 'Energi',
      };

  @override
  Widget build(BuildContext context) {
    final unread = !notification.isRead;
    final colors = Theme.of(context).colorScheme;
    final borderColor = unread
        ? _severityColor.withValues(alpha: 0.35)
        : AppTheme.cardBorder(context);

    return Card(
      color: unread ? colors.surface : colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: borderColor, width: unread ? 1.2 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _severityColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_severityIcon, color: _severityColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            style: TextStyle(
                              fontWeight:
                                  unread ? FontWeight.w700 : FontWeight.w600,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                        if (unread)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: _severityColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notification.message,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$_subsystemLabel • ${_formatTime(notification.timestamp)}',
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: Colors.grey[600]),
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

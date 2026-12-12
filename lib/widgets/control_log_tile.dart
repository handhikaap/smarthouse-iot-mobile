import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/device_control.dart';
import 'status_chip.dart';

/// Satu baris item pada daftar Riwayat Controlling.
class ControlLogTile extends StatelessWidget {
  final ControlLog log;

  const ControlLogTile({super.key, required this.log});

  Color get _statusColor => switch (log.status) {
        CommandExecutionStatus.sending => Colors.orange,
        CommandExecutionStatus.success => AppTheme.success,
        CommandExecutionStatus.failed => AppTheme.danger,
      };

  IconData get _statusIcon => switch (log.status) {
        CommandExecutionStatus.sending => Icons.sync,
        CommandExecutionStatus.success => Icons.check_circle_outline,
        CommandExecutionStatus.failed => Icons.error_outline,
      };

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(_statusIcon, color: _statusColor),
      title: Text(
        '${log.deviceName} • ${log.commandLabel}',
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      subtitle: Text(
        '${log.actor} • ${_formatTime(log.timestamp)}',
        style: const TextStyle(fontSize: 12),
      ),
      trailing: StatusChip(label: log.status.label, color: _statusColor),
    );
  }

  String _formatTime(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)} '
        '${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
  }
}

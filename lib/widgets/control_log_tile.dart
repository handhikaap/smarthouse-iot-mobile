import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/device_control.dart';
import 'status_chip.dart';

/// Satu baris item pada daftar Riwayat perintah.
class ControlLogTile extends StatelessWidget {
  final ControlLog log;

  const ControlLogTile({super.key, required this.log});

  LampTone get _tone => switch (log.status) {
        CommandExecutionStatus.sending => LampTone.pending,
        CommandExecutionStatus.success => LampTone.on,
        CommandExecutionStatus.failed => LampTone.alert,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${log.deviceName} · ${log.commandLabel}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${log.actor} · ${_formatTime(log.timestamp)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: c.textMuted,
                    fontFeatures: tabularFigures,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          StatusChip(label: log.status.label, tone: _tone),
        ],
      ),
    );
  }

  String _formatTime(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)} '
        '${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
  }
}

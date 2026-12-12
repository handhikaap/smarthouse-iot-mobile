import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/device_control.dart';
import 'status_chip.dart';

/// Kartu pengendalian satu perangkat dengan kotak ikon berwarna khas,
/// kotak info mode otomatisasi, dan tombol aksi manual.
class DeviceControlCard extends StatelessWidget {
  final ControllableDevice device;
  final bool isBusy;
  final ValueChanged<bool> onToggleAutoMode;
  final ValueChanged<bool> onTriggerAction;

  const DeviceControlCard({
    super.key,
    required this.device,
    required this.isBusy,
    required this.onToggleAutoMode,
    required this.onTriggerAction,
  });

  IconData get _icon => switch (device.id) {
        ControlDeviceId.parkingGate => Icons.garage_outlined,
        ControlDeviceId.clothesline => Icons.dry_cleaning_outlined,
        ControlDeviceId.houseLamp => Icons.lightbulb_outline_rounded,
        ControlDeviceId.safetyAlarm => Icons.campaign_outlined,
      };

  Color get _deviceAccent => switch (device.id) {
        ControlDeviceId.parkingGate => AppTheme.parkingAccent,
        ControlDeviceId.clothesline => AppTheme.laundryAccent,
        ControlDeviceId.houseLamp => AppTheme.warning,
        ControlDeviceId.safetyAlarm => AppTheme.danger,
      };

  @override
  Widget build(BuildContext context) {
    final isDangerDevice =
        device.id == ControlDeviceId.safetyAlarm && device.isActive;
    final stateColor = isDangerDevice
        ? AppTheme.danger
        : (device.isActive ? AppTheme.success : Colors.blueGrey);
    final iconColor = device.isActive ? _deviceAccent : Colors.blueGrey;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(_icon, color: iconColor, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.name,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        device.subsystemTitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                StatusChip(label: device.currentStateLabel, color: stateColor),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.subtleFill(context),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          device.isAutoMode ? 'Mode Otomatis' : 'Mode Manual',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          device.automationRule,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: Colors.grey[600], height: 1.3),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Switch(
                    value: device.isAutoMode,
                    onChanged: isBusy ? null : onToggleAutoMode,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (isBusy)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Mengirim perintah ke perangkat...',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: FilledButton(
                        onPressed: device.isActive
                            ? null
                            : () => onTriggerAction(true),
                        child: Text(device.actionOnLabel),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        onPressed: !device.isActive
                            ? null
                            : () => onTriggerAction(false),
                        child: Text(device.actionOffLabel),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/device_control.dart';
import 'status_chip.dart';

/// Kartu pengendalian satu perangkat: identitas + lampu status,
/// sakelar mode otomatis, lalu tombol aksi manual.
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

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    final isDangerDevice =
        device.id == ControlDeviceId.safetyAlarm && device.isActive;
    final tone = isDangerDevice
        ? LampTone.alert
        : (device.isActive ? LampTone.on : LampTone.off);

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(_icon, size: 20, color: c.textMuted),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        device.subsystemTitle,
                        style: TextStyle(fontSize: 13, color: c.textMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: StatusChip(
                    label: device.currentStateLabel,
                    tone: tone,
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          device.isAutoMode ? 'Mode otomatis' : 'Mode manual',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          device.automationRule,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: c.textSecondary,
                          ),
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
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: isBusy
                ? Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: c.raised,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Mengirim perintah ke perangkat',
                          style: TextStyle(
                            fontSize: 14,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  )
                : Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: device.isActive
                              ? null
                              : () => onTriggerAction(true),
                          child: Text(device.actionOnLabel),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: !device.isActive
                              ? null
                              : () => onTriggerAction(false),
                          child: Text(device.actionOffLabel),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

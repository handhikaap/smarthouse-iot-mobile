import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/device_control.dart';
import 'device_glyph.dart';
import 'motion_widgets.dart';
import 'status_chip.dart';

/// Kartu pengendalian satu perangkat: identitas + lampu status,
/// sakelar mode otomatis, lalu tombol aksi manual.
class DeviceControlCard extends StatelessWidget {
  final ControllableDevice device;

  /// Tahap perintah yang sedang berjalan; null = tidak ada perintah.
  final CommandPhase? phase;
  final ValueChanged<bool> onToggleAutoMode;
  final ValueChanged<bool> onTriggerAction;

  const DeviceControlCard({
    super.key,
    required this.device,
    required this.phase,
    required this.onToggleAutoMode,
    required this.onTriggerAction,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    final isBusy = phase != null;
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
                DeviceGlyph(device: device),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 2),
                      Text(
                        device.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        // Subsistem "Jemuran & Lampu" punya dua aktuator:
                        // tiap kartu cukup menyebut bagiannya sendiri.
                        switch (device.id) {
                          ControlDeviceId.clothesline => 'Jemuran',
                          ControlDeviceId.houseLamp => 'Lampu',
                          _ => device.subsystemTitle,
                        },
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
                        ValueChange(
                          value: device.isAutoMode,
                          child: Text(
                            device.isAutoMode ? 'Mode otomatis' : 'Mode manual',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: c.textPrimary,
                            ),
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
                    onChanged: isBusy
                        ? null
                        : (value) {
                            HouseHaptics.tap();
                            onToggleAutoMode(value);
                          },
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: StateSwitcher(
              child: isBusy
                  ? _PendingCommand(
                      key: const ValueKey('pending'),
                      phase: phase!,
                    )
                  : Row(
                      key: const ValueKey('actions'),
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: device.isActive
                                ? null
                                : () {
                                    HouseHaptics.tap();
                                    onTriggerAction(true);
                                  },
                            child: Text(device.actionOnLabel),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: !device.isActive
                                ? null
                                : () {
                                    HouseHaptics.tap();
                                    onTriggerAction(false);
                                  },
                            child: Text(device.actionOffLabel),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Baris pengganti tombol selama perintah berjalan: tahap saat ini
/// (ke server, lalu menunggu ESP32), dibacakan pembaca layar saat berganti.
class _PendingCommand extends StatelessWidget {
  final CommandPhase phase;

  const _PendingCommand({super.key, required this.phase});

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    return Semantics(
      liveRegion: true,
      label: phase.label,
      child: ExcludeSemantics(
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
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
              Flexible(
                child: ValueChange(
                  value: phase,
                  child: Text(
                    phase.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, color: c.textSecondary),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

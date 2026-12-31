import 'package:flutter/material.dart';

import '../core/theme/app_images.dart';
import '../core/theme/app_theme.dart';
import '../models/device_control.dart';
import 'status_chip.dart';

/// Kartu perangkat di grid Kontrol: foto, status, dan tombol daya.
/// Ketuk kartunya untuk mode otomatis dan aksi lengkap.
class DeviceTile extends StatelessWidget {
  final ControllableDevice device;

  /// Tahap perintah yang sedang berjalan; null = tidak ada perintah.
  final CommandPhase? phase;
  final VoidCallback onOpen;
  final ValueChanged<bool> onTriggerAction;

  const DeviceTile({
    super.key,
    required this.device,
    required this.phase,
    required this.onOpen,
    required this.onTriggerAction,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    final active = device.isActive;
    final danger = active && device.id == ControlDeviceId.safetyAlarm;
    final phase = this.phase;

    return Card(
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                ExcludeSemantics(
                  child: Image.asset(
                    device.id.photo,
                    height: 124,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned(
                  left: 8,
                  right: 4,
                  top: 4,
                  child: Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(6, 4, 10, 4),
                              decoration: ShapeDecoration(
                                color: c.surface.withValues(alpha: 0.94),
                                shape: const StadiumBorder(),
                              ),
                              child: StatusChip(
                                label: device.currentStateLabel,
                                tone: danger
                                    ? LampTone.alert
                                    : (active ? LampTone.on : LampTone.off),
                              ),
                            ),
                          ),
                        ),
                      ),
                      _PowerButton(
                        device: device,
                        phase: phase,
                        color: danger ? c.negative : c.accent,
                        onPressed: () {
                          HouseHaptics.tap();
                          onTriggerAction(!active);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    device.name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Semantics(
                    liveRegion: phase != null,
                    child: Text(
                      phase?.label ??
                          (device.isAutoMode ? 'Mode otomatis' : 'Mode manual'),
                      style: TextStyle(fontSize: 13, color: c.textMuted),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PowerButton extends StatelessWidget {
  final ControllableDevice device;
  final CommandPhase? phase;
  final Color color;
  final VoidCallback onPressed;

  const _PowerButton({
    required this.device,
    required this.phase,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    final action = device.isActive
        ? device.actionOffLabel
        : device.actionOnLabel;
    return IconButton(
      // Sebutkan akibatnya, bukan "daya": palang terbuka, jemuran masuk.
      tooltip: '$action · ${device.name}',
      onPressed: phase != null ? null : onPressed,
      style: IconButton.styleFrom(
        backgroundColor: device.isActive ? color : c.surface,
        foregroundColor: device.isActive ? c.onAccent : c.textPrimary,
        disabledBackgroundColor: c.surface,
        minimumSize: const Size.square(38),
        fixedSize: const Size.square(38),
        padding: EdgeInsets.zero,
      ),
      icon: phase != null
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.power_settings_new_rounded, size: 20),
    );
  }
}

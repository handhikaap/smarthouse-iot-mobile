import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/device_control.dart';
import 'motion_widgets.dart';

/// Gambar kecil aktuator yang mengikuti status yang SUDAH dikonfirmasi ESP32
/// (`device.isActive` dari server), bukan tombol yang baru ditekan:
/// palang terangkat, lampu menyala, jemuran bergeser keluar, sirine berbunyi.
///
/// Murni visual; status dibacakan pembaca layar lewat StatusChip di sebelahnya.
class DeviceGlyph extends StatelessWidget {
  final ControllableDevice device;

  const DeviceGlyph({super.key, required this.device});

  static const double _size = 40;

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    final motion = context.motion;
    final on = device.isActive;
    final isAlarm = device.id == ControlDeviceId.safetyAlarm;
    final tint = isAlarm ? c.negative : c.accent;
    final ink = on ? tint : c.textMuted;

    final Widget art = switch (device.id) {
      ControlDeviceId.parkingGate => _GateArt(open: on, color: ink),
      ControlDeviceId.houseLamp => Icon(
        on ? Icons.lightbulb_rounded : Icons.lightbulb_outline_rounded,
        size: 22,
        color: ink,
      ),
      ControlDeviceId.clothesline => AnimatedSlide(
        duration: motion.layout,
        curve: HouseMotion.standard,
        // Keluar = bergeser ke kanan (ke luar atap); masuk = ke kiri.
        offset: Offset(on ? 0.18 : -0.18, 0),
        child: Icon(Icons.dry_cleaning_outlined, size: 22, color: ink),
      ),
      ControlDeviceId.safetyAlarm => Icon(
        on ? Icons.campaign_rounded : Icons.campaign_outlined,
        size: 22,
        color: ink,
      ),
    };

    Widget tile = AnimatedContainer(
      duration: motion.component,
      curve: HouseMotion.standard,
      width: _size,
      height: _size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: on ? tint.withValues(alpha: 0.14) : c.raised,
        borderRadius: BorderRadius.circular(12),
      ),
      child: AnimatedSwitcher(
        duration: motion.micro,
        child: KeyedSubtree(key: ValueKey(on), child: art),
      ),
    );

    if (isAlarm) {
      // Gelombang suara melebar pelan selama sirine benar-benar menyala.
      tile = AmbientPulse(
        active: on,
        child: tile,
        builder: (context, t, child) => DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12 + 6 * t),
            border: Border.all(
              color: tint.withValues(alpha: on ? 0.45 * (1 - t) : 0),
              width: 1 + 3 * t,
            ),
          ),
          child: Padding(padding: const EdgeInsets.all(2), child: child),
        ),
      );
    } else {
      tile = Padding(padding: const EdgeInsets.all(2), child: tile);
    }

    return ExcludeSemantics(child: tile);
  }
}

/// Palang parkir: tiang di kiri, lengan berputar naik saat terbuka.
class _GateArt extends StatelessWidget {
  final bool open;
  final Color color;

  const _GateArt({required this.open, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 24,
      height: 20,
      child: Stack(
        children: [
          Positioned(
            left: 2,
            bottom: 0,
            child: Container(
              width: 4,
              height: 12,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ),
          Positioned(
            left: 4,
            bottom: 9,
            child: AnimatedRotation(
              duration: context.motion.layout,
              curve: HouseMotion.standard,
              // Servo membuka ±70° ke atas.
              turns: open ? -70 / 360 : 0,
              alignment: Alignment.centerLeft,
              child: Container(
                width: 19,
                height: 3,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'motion_widgets.dart';

/// Keadaan lampu indikator, seperti LED pada panel listrik rumah.
enum LampTone { on, off, alert, pending }

extension LampToneColor on LampTone {
  Color color(HouseColors c) => switch (this) {
    LampTone.on => c.accent,
    LampTone.off => c.textMuted,
    LampTone.alert => c.negative,
    LampTone.pending => c.caution,
  };
}

/// Lampu indikator: titik kecil berbingkai. Lampu mati digambar berongga.
///
/// Warna berganti dengan memudar. Lampu bahaya dan menunggu "bernapas" pelan
/// agar tertangkap mata tanpa berkedip; diam bila animasi dimatikan.
class IndicatorLamp extends StatelessWidget {
  final LampTone tone;
  final double size;

  const IndicatorLamp({super.key, required this.tone, this.size = 8});

  @override
  Widget build(BuildContext context) {
    final color = tone.color(context.house);
    final lit = tone != LampTone.off;
    final duration = context.motion.micro;

    final core = AnimatedContainer(
      duration: duration,
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: lit ? color : color.withValues(alpha: 0),
        border: Border.all(color: color, width: 1.5),
      ),
    );

    BoxDecoration halo(double alpha) => BoxDecoration(
      shape: BoxShape.circle,
      color: color.withValues(alpha: lit ? alpha : 0),
    );

    if (tone != LampTone.alert && tone != LampTone.pending) {
      return AnimatedContainer(
        duration: duration,
        width: size + 6,
        height: size + 6,
        alignment: Alignment.center,
        decoration: halo(0.16),
        child: core,
      );
    }
    return AmbientPulse(
      child: core,
      builder: (context, t, child) => Container(
        width: size + 6,
        height: size + 6,
        alignment: Alignment.center,
        decoration: halo(0.1 + 0.28 * t),
        child: child,
      ),
    );
  }
}

/// Status ringkas: lampu indikator + label netral.
/// Label hanya ikut berwarna saat bahaya agar mudah tertangkap mata.
class StatusChip extends StatelessWidget {
  final String label;
  final LampTone tone;

  const StatusChip({super.key, required this.label, required this.tone});

  factory StatusChip.online(bool isOnline) => StatusChip(
    label: isOnline ? 'Online' : 'Offline',
    tone: isOnline ? LampTone.on : LampTone.off,
  );

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IndicatorLamp(tone: tone),
        const SizedBox(width: 4),
        ValueChange(
          value: label,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: tone == LampTone.alert ? c.negative : c.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

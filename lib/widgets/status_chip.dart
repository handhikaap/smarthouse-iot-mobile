import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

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
class IndicatorLamp extends StatelessWidget {
  final LampTone tone;
  final double size;

  const IndicatorLamp({super.key, required this.tone, this.size = 8});

  @override
  Widget build(BuildContext context) {
    final color = tone.color(context.house);
    final lit = tone != LampTone.off;

    return Container(
      width: size + 6,
      height: size + 6,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: lit ? color.withValues(alpha: 0.16) : Colors.transparent,
      ),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: lit ? color : Colors.transparent,
          border: lit ? null : Border.all(color: color, width: 1.5),
        ),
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
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: tone == LampTone.alert ? c.negative : c.textSecondary,
          ),
        ),
      ],
    );
  }
}

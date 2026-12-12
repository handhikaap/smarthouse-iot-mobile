import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/subsystem_status.dart';
import 'status_chip.dart';

/// Kartu ringkasan satu subsistem di Dashboard dengan aksen warna khas
/// dan kotak metrik 2 kolom agar mudah dibaca sekilas.
class SubsystemCard extends StatelessWidget {
  final SubsystemStatus status;
  final VoidCallback? onTap;

  const SubsystemCard({super.key, required this.status, this.onTap});

  IconData get _icon => switch (status.type) {
        SubsystemType.parking => Icons.garage_outlined,
        SubsystemType.laundryLight => Icons.wb_sunny_outlined,
        SubsystemType.safety => Icons.shield_outlined,
        SubsystemType.energy => Icons.solar_power_outlined,
      };

  Color get _accent => switch (status.type) {
        SubsystemType.parking => AppTheme.parkingAccent,
        SubsystemType.laundryLight => AppTheme.laundryAccent,
        SubsystemType.safety => AppTheme.safetyAccent,
        SubsystemType.energy => AppTheme.energyAccent,
      };

  @override
  Widget build(BuildContext context) {
    final accent = status.hasAlert ? AppTheme.danger : _accent;
    final subtleBg = AppTheme.subtleFill(context);
    final borderColor = status.hasAlert
        ? AppTheme.danger.withValues(alpha: 0.45)
        : AppTheme.cardBorder(context);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: borderColor, width: status.hasAlert ? 1.4 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(_icon, color: accent, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      status.title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  if (status.hasAlert)
                    const StatusChip(label: 'Bahaya', color: AppTheme.danger)
                  else
                    StatusChip.online(status.isOnline),
                  if (onTap != null) ...[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.grey[500],
                      size: 22,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, constraints) {
                  final tileWidth = (constraints.maxWidth - 10) / 2;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final m in status.metrics)
                        Container(
                          width: tileWidth,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: subtleBg,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.label,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Colors.grey[600],
                                      fontSize: 11.5,
                                    ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${m.value} ${m.unit}'.trim(),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

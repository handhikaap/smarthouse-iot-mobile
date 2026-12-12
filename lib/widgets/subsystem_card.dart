import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/subsystem_status.dart';
import 'status_chip.dart';

/// Kartu ringkasan satu subsistem di Dashboard: judul, lampu status,
/// lalu nilai sensor dalam grid 2 kolom.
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

  @override
  Widget build(BuildContext context) {
    final c = context.house;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: status.hasAlert
              ? c.negative.withValues(alpha: 0.4)
              : c.hairline,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(_icon, size: 20, color: c.textMuted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      status.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  if (status.hasAlert)
                    const StatusChip(label: 'Bahaya', tone: LampTone.alert)
                  else
                    StatusChip.online(status.isOnline),
                  if (onTap != null) ...[
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right_rounded, size: 20, color: c.textMuted),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final cellWidth = (constraints.maxWidth - 16) / 2;
                  return Wrap(
                    spacing: 16,
                    runSpacing: 12,
                    children: [
                      for (final m in status.metrics)
                        SizedBox(
                          width: cellWidth,
                          child: _MetricCell(metric: m),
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

class _MetricCell extends StatelessWidget {
  final Metric metric;

  const _MetricCell({required this.metric});

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(metric.label, style: TextStyle(fontSize: 12, color: c.textMuted)),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(
            text: metric.value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: c.textPrimary,
              fontFeatures: tabularFigures,
            ),
            children: [
              if (metric.unit.isNotEmpty)
                TextSpan(
                  text: ' ${metric.unit}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: c.textSecondary,
                  ),
                ),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

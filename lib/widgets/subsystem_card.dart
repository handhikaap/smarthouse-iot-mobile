import 'package:flutter/material.dart';

import '../core/theme/app_images.dart';
import '../core/theme/app_theme.dart';
import '../models/subsystem_status.dart';
import 'motion_widgets.dart';
import 'status_chip.dart';

/// Kartu ringkasan satu subsistem di Dashboard: judul, lampu status,
/// lalu nilai sensor dalam grid 2 kolom.
class SubsystemCard extends StatelessWidget {
  final SubsystemStatus status;
  final VoidCallback? onTap;

  const SubsystemCard({super.key, required this.status, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.house;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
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
                  ExcludeSemantics(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(
                        status.type.photo,
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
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
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: c.textMuted,
                    ),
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
                          child: _MetricCell(
                            metric: m,
                            levelColor: status.hasAlert ? c.negative : c.accent,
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

class _MetricCell extends StatelessWidget {
  final Metric metric;
  final Color levelColor;

  const _MetricCell({required this.metric, required this.levelColor});

  /// Nilai persen (baterai, kelembapan) juga digambar sebagai batang 0–100.
  double? get _percent {
    if (metric.unit != '%') return null;
    final v = double.tryParse(metric.value.replaceAll(',', '.'));
    return v == null ? null : v.clamp(0, 100) / 100;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    final percent = _percent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(metric.label, style: TextStyle(fontSize: 12, color: c.textMuted)),
        const SizedBox(height: 4),
        ValueChange(
          value: metric.value,
          child: Text.rich(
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
        ),
        if (percent != null) ...[
          const SizedBox(height: 6),
          LevelBar(fraction: percent, color: levelColor),
        ],
      ],
    );
  }
}

/// Batang tipis 0–100%. Hanya batangnya yang meluncur ke nilai baru;
/// angka di atasnya selalu nilai sensor asli.
class LevelBar extends StatelessWidget {
  final double fraction;
  final Color color;

  const LevelBar({super.key, required this.fraction, required this.color});

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    final motion = context.motion;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: Container(
          height: 6,
          color: c.raised,
          alignment: AlignmentDirectional.centerStart,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: fraction),
            duration: motion.value,
            curve: HouseMotion.enter,
            builder: (context, f, _) => FractionallySizedBox(
              widthFactor: f,
              heightFactor: 1,
              child: AnimatedContainer(duration: motion.micro, color: color),
            ),
          ),
        ),
      ),
    );
  }
}

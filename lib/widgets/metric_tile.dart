import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/subsystem_status.dart';
import 'motion_widgets.dart';

/// Kotak satu metrik utama di Beranda: ikon, nilai terkini, dan garis kecil
/// dari pembacaan yang diterima sejak aplikasi dibuka.
class MetricTile extends StatelessWidget {
  final Metric metric;
  final IconData icon;
  final Color color;
  final List<double> trend;
  final VoidCallback onTap;

  const MetricTile({
    super.key,
    required this.metric,
    required this.icon,
    required this.color,
    required this.trend,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, size: 22, color: color),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ValueChange(
                          value: metric.value,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text.rich(
                              TextSpan(
                                text: metric.value,
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                  color: c.textPrimary,
                                  fontFeatures: tabularFigures,
                                ),
                                children: [
                                  if (metric.unit.isNotEmpty)
                                    TextSpan(
                                      text: ' ${metric.unit}',
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                ],
                              ),
                              maxLines: 1,
                            ),
                          ),
                        ),
                        Text(
                          metric.label,
                          style: TextStyle(fontSize: 12, color: c.textMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 22,
                child: CustomPaint(painter: _SparklinePainter(trend, color)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> values;
  final Color color;

  const _SparklinePainter(this.values, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return; // satu titik belum menjadi garis
    final min = values.reduce((a, b) => a < b ? a : b);
    final max = values.reduce((a, b) => a > b ? a : b);
    final range = max - min;
    const inset = 3.0;
    final path = Path();
    late Offset last;
    for (var i = 0; i < values.length; i++) {
      final t = range == 0 ? 0.5 : (values[i] - min) / range;
      last = Offset(
        inset + (size.width - inset * 2) * i / (values.length - 1),
        size.height - inset - t * (size.height - inset * 2),
      );
      i == 0 ? path.moveTo(last.dx, last.dy) : path.lineTo(last.dx, last.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(last, 2.8, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparklinePainter old) =>
      old.color != color || !identical(old.values, values);
}

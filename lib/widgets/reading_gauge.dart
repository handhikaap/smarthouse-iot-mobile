import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/sensor_history.dart';

/// Letak [value] pada skala [min]..[max] sebagai 0..1. Skala tanpa rentang
/// (semua pembacaan sama) digambar di tengah.
double gaugeFraction(double value, double min, double max) =>
    max <= min ? 0.5 : ((value - min) / (max - min)).clamp(0.0, 1.0);

/// Pengukuran terakhir satu parameter pada busur melingkar. Hanya baca.
///
/// Skala 0–100 untuk persen, selain itu nilai terendah–tertinggi pada periode
/// yang dipilih (termasuk ambang bahaya bila ada).
class ReadingGauge extends StatelessWidget {
  final SensorSeries series;

  const ReadingGauge({super.key, required this.series});

  @override
  Widget build(BuildContext context) {
    final latest = series.recentPoints.firstOrNull;
    if (latest == null) return const SizedBox.shrink();

    final c = context.house;
    final value = latest.value;
    final threshold = series.alertThreshold;
    final isPercent = series.unit == '%';
    final min = isPercent ? 0.0 : math.min(series.min, value);
    final max = isPercent
        ? 100.0
        : [series.max, value, ?threshold].reduce(math.max);
    final color = threshold != null && value > threshold
        ? c.negative
        : c.accent;

    final unit = series.unit.isEmpty ? '' : ' ${series.unit}';
    final time = _formatTime(latest.timestamp);
    final endStyle = TextStyle(
      fontSize: 12,
      color: c.textMuted,
      fontFeatures: tabularFigures,
    );

    return Semantics(
      container: true,
      label:
          '${series.parameterName} ${formatReading(value)}$unit, '
          'diukur $time, skala ${formatReading(min)} sampai '
          '${formatReading(max)}$unit',
      child: ExcludeSemantics(
        child: Center(
          child: SizedBox(
            width: 248,
            height: 218,
            child: Stack(
              children: [
                Positioned.fill(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: gaugeFraction(value, min, max)),
                    duration: context.motion.layout,
                    curve: HouseMotion.enter,
                    builder: (context, f, _) => CustomPaint(
                      painter: _GaugePainter(
                        fraction: f,
                        track: c.raised,
                        color: color,
                        knob: c.surface,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 44,
                  right: 44,
                  top: 58,
                  height: 108,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      children: [
                        Text.rich(
                          TextSpan(
                            text: formatReading(value),
                            style: TextStyle(
                              fontSize: 48,
                              height: 1.1,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                              fontFeatures: tabularFigures,
                            ),
                            children: [
                              TextSpan(
                                text: unit,
                                style: const TextStyle(fontSize: 20),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          series.parameterName,
                          style: TextStyle(
                            fontSize: 14,
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(time, style: endStyle),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 20,
                  child: Row(
                    children: [
                      for (final v in [min, max])
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${formatReading(v)}$unit',
                              style: endStyle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)} ${two(dt.hour)}:${two(dt.minute)}';
  }
}

class _GaugePainter extends CustomPainter {
  final double fraction;
  final Color track;
  final Color color;
  final Color knob;

  const _GaugePainter({
    required this.fraction,
    required this.track,
    required this.color,
    required this.knob,
  });

  static const double _start = 150 * math.pi / 180;
  static const double _sweep = 240 * math.pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.width / 2);
    final radius = size.width / 2 - 14;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, _start, _sweep, false, stroke..color = track);
    canvas.drawArc(
      rect,
      _start,
      _sweep * fraction,
      false,
      stroke..color = color,
    );
    final end =
        center + Offset.fromDirection(_start + _sweep * fraction, radius);
    canvas.drawCircle(end, 12, Paint()..color = color);
    canvas.drawCircle(end, 8, Paint()..color = knob);
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.fraction != fraction ||
      old.track != track ||
      old.color != color ||
      old.knob != knob;
}

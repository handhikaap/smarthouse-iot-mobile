import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/sensor_history.dart';

/// Grafik garis riwayat sensor: satu garis aksen di atas grid redup,
/// dengan titik pada nilai terakhir sebagai penanda "nyala" saat ini.
class HistoryLineChart extends StatelessWidget {
  final SensorSeries series;
  final HistoryPeriod period;
  final Color color;

  const HistoryLineChart({
    super.key,
    required this.series,
    required this.period,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    final points = series.points;
    if (points.isEmpty) {
      return SizedBox(
        height: 240,
        child: Center(
          child: Text(
            'Belum ada data pada periode ini',
            style: TextStyle(color: c.textSecondary),
          ),
        ),
      );
    }

    final spots = List<FlSpot>.generate(
      points.length,
      (i) => FlSpot(i.toDouble(), points[i].value),
    );
    final lastX = spots.last.x;

    // Ruang kosong di atas nilai tertinggi agar tooltip (2 baris) muat di atas
    // titik puncak dan tidak terpotong tepi grafik.
    final values = points.map((p) => p.value);
    final dataMin = values.reduce((a, b) => a < b ? a : b);
    final dataMax = values.reduce((a, b) => a > b ? a : b);
    final range = dataMax - dataMin;
    final span = range > 0
        ? range
        : (dataMax.abs() * 0.1).clamp(1.0, double.infinity);
    final minY = dataMin - span * 0.1;
    final maxY = dataMax + span * 0.45;

    final axisDecimals = (maxY - minY) < 10 ? 1 : 0;
    final bottomInterval = (points.length / 4).ceilToDouble().clamp(1.0, 100.0);
    final axisStyle = TextStyle(
      fontSize: 12,
      color: c.textMuted,
      fontFeatures: tabularFigures,
    );

    return SizedBox(
      height: 240,
      child: Padding(
        padding: const EdgeInsets.only(right: 8, top: 12),
        child: LineChart(
          LineChartData(
            minY: minY,
            maxY: maxY,
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: c.hairline, strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40,
                  getTitlesWidget: (value, meta) {
                    if (value == meta.min || value == meta.max) {
                      return const SizedBox.shrink();
                    }
                    return Text(
                      value.toStringAsFixed(axisDecimals),
                      style: axisStyle,
                    );
                  },
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  interval: bottomInterval,
                  getTitlesWidget: (value, meta) {
                    final index = value.round();
                    if (index < 0 || index >= points.length) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _formatAxisTime(points[index].timestamp),
                        style: axisStyle,
                      ),
                    );
                  },
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              getTouchedSpotIndicator: (bar, indexes) => indexes
                  .map(
                    (_) => TouchedSpotIndicatorData(
                      FlLine(color: c.textMuted, strokeWidth: 1),
                      FlDotData(
                        getDotPainter: (spot, percent, bar, index) =>
                            FlDotCirclePainter(
                              radius: 4,
                              color: color,
                              strokeWidth: 2,
                              strokeColor: c.surface,
                            ),
                      ),
                    ),
                  )
                  .toList(),
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => c.textPrimary,
                tooltipBorderRadius: BorderRadius.circular(8),
                tooltipMargin: 10,
                // Jangan pernah keluar dari kotak grafik (atas, kiri, kanan).
                fitInsideVertically: true,
                fitInsideHorizontally: true,
                getTooltipItems: (touchedSpots) {
                  return touchedSpots.map((spot) {
                    final idx = spot.x.round().clamp(0, points.length - 1);
                    final pt = points[idx];
                    return LineTooltipItem(
                      '${pt.value} ${series.unit}\n',
                      TextStyle(
                        color: c.canvas,
                        fontWeight: FontWeight.w500,
                        fontSize: 13,
                        fontFeatures: tabularFigures,
                      ),
                      children: [
                        TextSpan(
                          text: _formatFullTime(pt.timestamp),
                          style: TextStyle(
                            color: c.canvas.withValues(alpha: 0.72),
                            fontWeight: FontWeight.w400,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    );
                  }).toList();
                },
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: spots,
                isCurved: true,
                preventCurveOverShooting: true,
                color: color,
                barWidth: 2,
                isStrokeCapRound: true,
                dotData: FlDotData(
                  show: true,
                  checkToShowDot: (spot, _) => spot.x == lastX,
                  getDotPainter: (spot, percent, bar, index) =>
                      FlDotCirclePainter(
                        radius: 4,
                        color: color,
                        strokeWidth: 3,
                        strokeColor: color.withValues(alpha: 0.2),
                      ),
                ),
                belowBarData: BarAreaData(
                  show: true,
                  color: color.withValues(alpha: 0.06),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatAxisTime(DateTime dt) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    if (period == HistoryPeriod.day1) {
      return '${twoDigits(dt.hour)}:${twoDigits(dt.minute)}';
    }
    return '${twoDigits(dt.day)}/${twoDigits(dt.month)}';
  }

  String _formatFullTime(DateTime dt) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${twoDigits(dt.day)}/${twoDigits(dt.month)} '
        '${twoDigits(dt.hour)}:${twoDigits(dt.minute)}';
  }
}

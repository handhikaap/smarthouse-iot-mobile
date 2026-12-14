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

    // Sumbu X = menit sejak titik pertama, supaya jarak antartitik sesuai
    // selisih waktu sebenarnya (bukan urutan data).
    final t0 = points.first.timestamp;
    final spots = [
      for (final p in points)
        FlSpot(p.timestamp.difference(t0).inMinutes.toDouble(), p.value),
    ];
    final lastX = spots.last.x;
    final maxX = lastX > 0 ? lastX : 1.0;
    final bottomInterval = maxX / 4; // 5 label: kedua ujung + 3 di tengah
    final showDate = lastX > 24 * 60; // rentang > 1 hari: tampilkan tanggal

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
            minX: 0,
            maxX: maxX,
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
                  reservedSize: 32,
                  interval: bottomInterval,
                  getTitlesWidget: (value, meta) {
                    final isEdge = value == meta.min || value == meta.max;
                    // Satu titik data: cukup satu label. Juga buang label
                    // tengah yang (karena pembulatan) menempel ke label ujung.
                    if ((lastX == 0 && value != meta.min) ||
                        (!isEdge && meta.max - value < bottomInterval / 2)) {
                      return const SizedBox.shrink();
                    }
                    final time = t0.add(Duration(minutes: value.round()));
                    return SideTitleWidget(
                      meta: meta,
                      space: 10,
                      // Label ujung digeser ke dalam agar tidak keluar kartu.
                      fitInside: SideTitleFitInsideData.fromTitleMeta(
                        meta,
                        distanceFromEdge: 0,
                      ),
                      child: Text(
                        _formatAxisTime(time, showDate: showDate),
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
                    final pt = points[spot.spotIndex];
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

  String _formatAxisTime(DateTime dt, {required bool showDate}) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    if (!showDate) {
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

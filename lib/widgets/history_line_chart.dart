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

  /// Ujung kanan sumbu waktu; default saat ini (diisi tetap di tes).
  final DateTime? now;

  const HistoryLineChart({
    super.key,
    required this.series,
    required this.period,
    required this.color,
    this.now,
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

    // Sumbu X selebar periode yang dipilih (bukan sebatas data), supaya hari
    // tanpa data terlihat kosong. Satuan: menit sejak tengah malam hari awal
    // periode, agar label jatuh di jam/tanggal bulat.
    final end = now ?? DateTime.now();
    final start = end.subtract(Duration(days: period.days));
    final base = DateTime(start.year, start.month, start.day);
    double xOf(DateTime t) => t.difference(base).inMinutes.toDouble();
    final spanMinutes = end.difference(start).inMinutes;

    // Jeda > 2 bucket (sensor/bridge mati) diputus, bukan ditarik garis.
    // Pita min–maks per bucket (dari Supabase): puncak singkat, mis. gas
    // bocor, tetap terlihat walau garis utamanya rata-rata.
    final hasBand = points.any((p) => p.min != null && p.max != null);
    final byX = <double, HistoryPoint>{};
    final spots = <FlSpot>[];
    final minSpots = <FlSpot>[];
    final maxSpots = <FlSpot>[];
    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      final x = xOf(p.timestamp);
      final gapMinutes = i == 0
          ? 0
          : p.timestamp.difference(points[i - 1].timestamp).inMinutes;
      if (gapMinutes > period.bucketMinutes * 2) {
        spots.add(FlSpot.nullSpot);
        minSpots.add(FlSpot.nullSpot);
        maxSpots.add(FlSpot.nullSpot);
      }
      byX[x] = p;
      spots.add(FlSpot(x, p.value));
      minSpots.add(FlSpot(x, p.min ?? p.value));
      maxSpots.add(FlSpot(x, p.max ?? p.value));
    }
    final minX = xOf(start);
    final lastX = xOf(points.last.timestamp);
    final maxX = xOf(end);

    // Jarak label: langkah bulat terkecil yang menghasilkan ≤5 label.
    const steps = [10, 15, 30, 60, 120, 180, 240, 360, 720, 1440, 2880, 4320];
    final step = steps.firstWhere(
      (s) => spanMinutes / s <= 5,
      orElse: () => 10080,
    );
    final hasInnerTick = ((minX / step).floor() + 1) * step < maxX;

    // Ruang kosong di atas nilai tertinggi agar tooltip (2 baris) muat di atas
    // titik puncak dan tidak terpotong tepi grafik.
    // Ambang bahaya dari server (gas_alert_ppm). Ikut dihitung ke rentang Y
    // agar garisnya selalu tampak sebagai konteks.
    final threshold = series.alertThreshold;
    final values = [
      for (final p in points) ...[p.value, ?p.min, ?p.max],
      ?threshold,
    ];
    final dataMin = values.reduce((a, b) => a < b ? a : b);
    final dataMax = values.reduce((a, b) => a > b ? a : b);
    final range = dataMax - dataMin;
    final span = range > 0
        ? range
        : (dataMax.abs() * 0.1).clamp(1.0, double.infinity);
    final minY = dataMin - span * 0.1;
    final maxY = dataMax + span * 0.45;

    // Besaran cacahan (jumlah mobil): rentang tiap bucket bulat. Sumbu Y hanya
    // berlabel bilangan bulat agar tidak terbaca "0.5 mobil".
    bool isWhole(double v) => v == v.roundToDouble();
    final integerValued = points.every(
      (p) => isWhole(p.min ?? p.value) && isWhole(p.max ?? p.value),
    );
    final axisDecimals = !integerValued && (maxY - minY) < 10 ? 1 : 0;
    final axisInterval = integerValued && (maxY - minY) <= 10 ? 1.0 : null;

    // Batas bucket sama dengan get_history (lebar bucketMinutes, mulai tengah
    // malam lokal): bucket yang terpotong awal periode atau masih berjalan
    // berisi lebih sedikit data, ditandai di tooltip.
    final bucket = Duration(minutes: period.bucketMinutes);
    final origin = DateTime.utc(2000).subtract(end.timeZoneOffset);
    bool isPartial(HistoryPoint p) {
      final k = p.timestamp.difference(origin).inMinutes ~/ period.bucketMinutes;
      final binStart = origin.add(bucket * k);
      return binStart.isBefore(start) || binStart.add(bucket).isAfter(end);
    }
    final axisStyle = TextStyle(
      fontSize: 12,
      color: c.textMuted,
      fontFeatures: tabularFigures,
    );

    // Kanvas grafik tidak terbaca TalkBack/VoiceOver: ringkas isinya.
    const fmt = formatReading;
    final unit = series.unit.isEmpty ? '' : ' ${series.unit}';
    final last = points.last;
    final summary =
        'Grafik ${series.parameterName}, ${points.length} titik, '
        'terendah ${fmt(series.min)}$unit, tertinggi ${fmt(series.max)}$unit, '
        'terakhir ${fmt(last.value)}$unit pukul ${_formatFullTime(last.timestamp)}';

    return Semantics(
      label: summary,
      container: true,
      child: ExcludeSemantics(
        child: SizedBox(
          height: 240,
          child: Padding(
            padding: const EdgeInsets.only(right: 8, top: 12),
            child: LineChart(
              // Kartu ini dibuat ulang per periode/parameter (lihat layar detail),
              // jadi animasi bawaan hanya menggambar masuk, bukan memelintir data.
              duration: context.motion.value,
              curve: HouseMotion.enter,
              LineChartData(
                minX: minX,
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
                // Titik sedikit sebelum awal periode (data diambil lebih dulu)
                // tidak boleh tergambar di luar sumbu.
                clipData: const FlClipData.horizontal(),
                // Garis rata-rata periode (dari data mentah bila ada) sebagai acuan
                // membaca naik-turun; putus-putus agar tidak dikira data.
                extraLinesData: ExtraLinesData(
                  horizontalLines: [
                    if (series.average >= minY && series.average <= maxY)
                      HorizontalLine(
                        y: series.average,
                        color: c.textMuted.withValues(alpha: 0.6),
                        strokeWidth: 1,
                        dashArray: const [4, 4],
                        // Kiri: ujung kanan selalu ditempati titik terbaru.
                        label: HorizontalLineLabel(
                          show: true,
                          alignment: Alignment.topLeft,
                          padding: const EdgeInsets.only(left: 4, bottom: 2),
                          style: axisStyle,
                          labelResolver: (_) => 'rata-rata',
                        ),
                      ),
                    if (threshold != null)
                      HorizontalLine(
                        y: threshold,
                        color: c.negative.withValues(alpha: 0.6),
                        strokeWidth: 1,
                        dashArray: const [6, 3],
                        label: HorizontalLineLabel(
                          show: true,
                          alignment: Alignment.topLeft,
                          padding: const EdgeInsets.only(left: 4, bottom: 2),
                          style: axisStyle.copyWith(color: c.negative),
                          labelResolver: (_) => 'batas bahaya',
                        ),
                      ),
                  ],
                ),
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
                      interval: axisInterval,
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
                      interval: step.toDouble(),
                      getTitlesWidget: (value, meta) {
                        final isEdge = value == meta.min || value == meta.max;
                        // Label ujung (jam tidak bulat) hanya dipakai bila tidak
                        // ada label bulat di dalam rentang.
                        if (isEdge && hasInnerTick) {
                          return const SizedBox.shrink();
                        }
                        final time = base.add(Duration(minutes: value.round()));
                        return SideTitleWidget(
                          meta: meta,
                          space: 10,
                          // Label ujung digeser ke dalam agar tidak keluar kartu.
                          fitInside: SideTitleFitInsideData.fromTitleMeta(
                            meta,
                            distanceFromEdge: 0,
                          ),
                          child: Text(
                            _formatAxisTime(time, step: step),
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
                        final pt = byX[spot.x]!;
                        final range =
                            pt.min != null &&
                                pt.max != null &&
                                pt.min != pt.max
                            ? 'rentang ${fmt(pt.min!)}–${fmt(pt.max!)}\n'
                            : '';
                        final partial = hasBand && isPartial(pt)
                            ? 'bucket belum penuh\n'
                            : '';
                        // Titik server = rata-rata bucket; sebut jelas agar
                        // "0.8 mobil" terbaca sebagai rata-rata, bukan jumlah.
                        return LineTooltipItem(
                          '${hasBand ? 'rata-rata ' : ''}'
                          '${fmt(pt.value)} ${series.unit}\n',
                          TextStyle(
                            color: c.canvas,
                            fontWeight: FontWeight.w500,
                            fontSize: 13,
                            fontFeatures: tabularFigures,
                          ),
                          children: [
                            TextSpan(
                              text:
                                  '$range$partial${_formatFullTime(pt.timestamp)}',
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
                    // Garis lurus: lengkungan mengarang nilai di antara titik.
                    isCurved: false,
                    color: color,
                    barWidth: 2,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: true,
                      // Titik terakhir, plus titik yang terisolasi jeda di kedua
                      // sisinya (tanpa titik, nilainya tidak tergambar sama sekali).
                      checkToShowDot: (spot, bar) {
                        final i = bar.spots.indexOf(spot);
                        bool gap(int j) =>
                            j < 0 ||
                            j >= bar.spots.length ||
                            bar.spots[j].isNull();
                        return spot.x == lastX || (gap(i - 1) && gap(i + 1));
                      },
                      getDotPainter: (spot, percent, bar, index) =>
                          FlDotCirclePainter(
                            radius: 4,
                            color: color,
                            strokeWidth: 3,
                            strokeColor: color.withValues(alpha: 0.2),
                          ),
                    ),
                    belowBarData: BarAreaData(
                      show: !hasBand,
                      color: color.withValues(alpha: 0.06),
                    ),
                  ),
                  // Batas bawah/atas pita: tidak digambar dan tidak bisa
                  // disentuh, hanya dipakai betweenBarsData.
                  if (hasBand) ...[
                    LineChartBarData(show: false, spots: minSpots),
                    LineChartBarData(show: false, spots: maxSpots),
                  ],
                ],
                betweenBarsData: [
                  if (hasBand)
                    BetweenBarsData(
                      fromIndex: 1,
                      toIndex: 2,
                      color: color.withValues(alpha: 0.14),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Jam untuk langkah < 1 hari (tengah malam tetap "00:00"); tanggal untuk
  /// langkah harian.
  String _formatAxisTime(DateTime dt, {required int step}) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    if (step < 1440) {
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

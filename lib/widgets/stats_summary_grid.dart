import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/sensor_history.dart';

/// 4 statistik wajib modul: Rata-rata, Minimum, Maksimum, Jumlah data.
/// Satu kartu 2×2 dipisah garis tipis, isinya angka saja.
class StatsSummaryGrid extends StatelessWidget {
  final SensorSeries series;

  const StatsSummaryGrid({super.key, required this.series});

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    final latest = series.latestTimestamp;
    String fmt(double v) => v.toStringAsFixed(1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: Column(
            children: [
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _StatCell(
                      label: 'Rata-rata',
                      value: fmt(series.average),
                      unit: series.unit,
                    ),
                    const VerticalDivider(width: 1),
                    _StatCell(
                      label: 'Jumlah data',
                      value: '${series.count}',
                      unit: 'sampel',
                    ),
                  ],
                ),
              ),
              const Divider(),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _StatCell(
                      label: 'Minimum',
                      value: fmt(series.min),
                      unit: series.unit,
                    ),
                    const VerticalDivider(width: 1),
                    _StatCell(
                      label: 'Maksimum',
                      value: fmt(series.max),
                      unit: series.unit,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (latest != null) ...[
          const SizedBox(height: 8),
          Text(
            'Pembaruan terakhir ${_formatDateTime(latest)}',
            style: TextStyle(
              fontSize: 12,
              color: c.textMuted,
              fontFeatures: tabularFigures,
            ),
          ),
        ],
      ],
    );
  }

  String _formatDateTime(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year} '
        '${two(dt.hour)}:${two(dt.minute)}';
  }
}

class _StatCell extends StatelessWidget {
  final String label;
  final String value;
  final String unit;

  const _StatCell({
    required this.label,
    required this.value,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 12, color: c.textMuted)),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                text: value,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w500,
                  color: c.textPrimary,
                  fontFeatures: tabularFigures,
                ),
                children: [
                  if (unit.isNotEmpty)
                    TextSpan(
                      text: ' $unit',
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
        ),
      ),
    );
  }
}

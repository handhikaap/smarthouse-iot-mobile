import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/sensor_history.dart';

/// Menampilkan 4 statistik wajib modul: Rata-rata, Minimum, Maksimum, Jumlah Data,
/// dengan ikon kecil dan angka tabular agar rapi.
class StatsSummaryGrid extends StatelessWidget {
  final SensorSeries series;

  const StatsSummaryGrid({super.key, required this.series});

  @override
  Widget build(BuildContext context) {
    final unitSuffix = series.unit.isEmpty ? '' : ' ${series.unit}';
    final latest = series.latestTimestamp;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.15,
          children: [
            _StatTile(
              icon: Icons.show_chart_rounded,
              color: AppTheme.primary,
              label: 'Rata-rata',
              value: '${series.average.toStringAsFixed(1)}$unitSuffix',
            ),
            _StatTile(
              icon: Icons.south_rounded,
              color: AppTheme.parkingAccent,
              label: 'Minimum',
              value: '${series.min.toStringAsFixed(1)}$unitSuffix',
            ),
            _StatTile(
              icon: Icons.north_rounded,
              color: AppTheme.warning,
              label: 'Maksimum',
              value: '${series.max.toStringAsFixed(1)}$unitSuffix',
            ),
            _StatTile(
              icon: Icons.analytics_outlined,
              color: AppTheme.energyAccent,
              label: 'Jumlah Data',
              value: '${series.count} sampel',
            ),
          ],
        ),
        if (latest != null) ...[
          const SizedBox(height: 10),
          Text(
            'Pembaruan terakhir: ${_formatDateTime(latest)}',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: Colors.grey[600]),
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

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _StatTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.grey[600],
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

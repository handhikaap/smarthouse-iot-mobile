import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/sensor_history.dart';
import '../../models/subsystem_status.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/subsystem_detail_provider.dart';
import '../../services/smart_house_service.dart';
import '../../widgets/history_line_chart.dart';
import '../../widgets/stats_summary_grid.dart';
import '../../widgets/status_chip.dart';

/// Halaman Detail Monitoring satu subsistem:
/// menampilkan nilai terkini, filter periode 1–30 hari, grafik historis,
/// statistik periode, dan riwayat pengukuran terbaru.
class SubsystemDetailScreen extends StatelessWidget {
  final SubsystemType type;

  const SubsystemDetailScreen({super.key, required this.type});

  @override
  Widget build(BuildContext context) {
    // Provider khusus halaman ini: otomatis dibuat saat halaman dibuka
    // dan otomatis dibersihkan dari memori saat user menekan tombol Kembali.
    return ChangeNotifierProvider(
      create: (ctx) => SubsystemDetailProvider(
        ctx.read<SmartHouseService>(),
        subsystemType: type,
      ),
      child: _SubsystemDetailView(type: type),
    );
  }
}

class _SubsystemDetailView extends StatelessWidget {
  final SubsystemType type;

  const _SubsystemDetailView({required this.type});

  @override
  Widget build(BuildContext context) {
    final dashboardVm = context.watch<DashboardProvider>();
    final detailVm = context.watch<SubsystemDetailProvider>();

    final liveStatus = dashboardVm.subsystems
        .where((s) => s.type == type)
        .firstOrNull;
    final accentColor = (liveStatus?.hasAlert ?? false)
        ? AppTheme.danger
        : AppTheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: Text(liveStatus?.title ?? 'Detail Subsistem'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang grafik',
            icon: const Icon(Icons.refresh),
            onPressed: detailVm.loadHistory,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (liveStatus != null) ...[
            _LiveMetricsCard(status: liveStatus),
            const SizedBox(height: 20),
          ],
          Text(
            'Riwayat & Pengolahan Data',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          _PeriodSelector(
            selected: detailVm.period,
            onSelected: detailVm.selectPeriod,
          ),
          const SizedBox(height: 12),
          if (detailVm.seriesList.length > 1) ...[
            _SeriesSelector(
              seriesList: detailVm.seriesList,
              selectedIndex: detailVm.selectedSeriesIndex,
              onSelected: detailVm.selectSeries,
            ),
            const SizedBox(height: 12),
          ],
          _buildHistorySection(context, detailVm, accentColor),
        ],
      ),
    );
  }

  Widget _buildHistorySection(
    BuildContext context,
    SubsystemDetailProvider vm,
    Color accentColor,
  ) {
    if (vm.isLoading) {
      return const SizedBox(
        height: 240,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (vm.error != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(vm.error!),
        ),
      );
    }

    final series = vm.currentSeries;
    if (series == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text('Data historis belum tersedia untuk subsistem ini.'),
        ),
      );
    }

    final recentPoints = series.points.reversed.take(5).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${series.parameterName} (${series.unit})',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                HistoryLineChart(
                  series: series,
                  period: vm.period,
                  color: accentColor,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Statistik (${vm.period.label})',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        StatsSummaryGrid(series: series),
        const SizedBox(height: 20),
        Text(
          '5 Pengukuran Terakhir',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              for (var i = 0; i < recentPoints.length; i++) ...[
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.schedule, size: 18),
                  title: Text(_formatTimestamp(recentPoints[i].timestamp)),
                  trailing: Text(
                    '${recentPoints[i].value} ${series.unit}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                if (i < recentPoints.length - 1) const Divider(height: 1),
              ],
            ],
          ),
        ),
      ],
    );
  }

  String _formatTimestamp(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year} '
        '${two(dt.hour)}:${two(dt.minute)}';
  }
}

class _LiveMetricsCard extends StatelessWidget {
  final SubsystemStatus status;

  const _LiveMetricsCard({required this.status});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Kondisi Terkini',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Row(
                  children: [
                    StatusChip.online(status.isOnline),
                    if (status.hasAlert) ...[
                      const SizedBox(width: 6),
                      const StatusChip(label: 'Bahaya', color: AppTheme.danger),
                    ],
                  ],
                ),
              ],
            ),
            const Divider(height: 24),
            for (final m in status.metrics)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(m.label),
                    Text(
                      '${m.value} ${m.unit}'.trim(),
                      style: const TextStyle(fontWeight: FontWeight.bold),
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

class _PeriodSelector extends StatelessWidget {
  final HistoryPeriod selected;
  final ValueChanged<HistoryPeriod> onSelected;

  const _PeriodSelector({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final p in HistoryPeriod.values)
          ChoiceChip(
            label: Text(p.label),
            selected: p == selected,
            onSelected: (_) => onSelected(p),
          ),
      ],
    );
  }
}

class _SeriesSelector extends StatelessWidget {
  final List<SensorSeries> seriesList;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const _SeriesSelector({
    required this.seriesList,
    required this.selectedIndex,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: [
        for (var i = 0; i < seriesList.length; i++)
          ChoiceChip(
            label: Text(seriesList[i].parameterName),
            selected: i == selectedIndex,
            onSelected: (_) => onSelected(i),
          ),
      ],
    );
  }
}

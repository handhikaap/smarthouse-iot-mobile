import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_images.dart';
import '../../core/theme/app_theme.dart';
import '../../models/sensor_history.dart';
import '../../models/subsystem_status.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/subsystem_detail_provider.dart';
import '../../services/smart_house_service.dart';
import '../../widgets/error_retry.dart';
import '../../widgets/history_line_chart.dart';
import '../../widgets/motion_widgets.dart';
import '../../widgets/photo_header.dart';
import '../../widgets/reading_gauge.dart';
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
    final c = context.house;
    final dashboardVm = context.watch<DashboardProvider>();
    final detailVm = context.watch<SubsystemDetailProvider>();

    final liveStatus = dashboardVm.subsystems
        .where((s) => s.type == type)
        .firstOrNull;
    final lineColor = (liveStatus?.hasAlert ?? false) ? c.negative : c.accent;

    final textScale = MediaQuery.textScalerOf(context).scale(1);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: c.canvas,
            // Label metrik ikut membesar bersama teks (aksesibilitas).
            expandedHeight: 260 + 110 * (textScale - 1).clamp(0, 2),
            leadingWidth: 68,
            leading: Center(child: BackButton(style: roundIconStyle(context))),
            title: Text(liveStatus?.title ?? 'Detail subsistem'),
            actions: [
              IconButton(
                tooltip: 'Muat ulang grafik',
                style: roundIconStyle(context),
                icon: const Icon(Icons.refresh_rounded),
                onPressed: detailVm.loadHistory,
              ),
              const SizedBox(width: 12),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: PhotoHeader(
                image: type.photo,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    MediaQuery.paddingOf(context).top + kToolbarHeight + 16,
                    16,
                    36,
                  ),
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final m
                            in liveStatus?.metrics.take(3) ?? <Metric>[])
                          _FloatingMetric(metric: m),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(24),
              child: Container(
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.canvas,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                ),
              ),
            ),
          ),
          // Halaman ini tanpa NavigationBar, jadi inset tombol navigasi Android
          // (edge-to-edge) harus ditangani sendiri.
          SliverSafeArea(
            top: false,
            sliver: SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              sliver: SliverList.list(
                children: [
                  if (detailVm.seriesList.length > 1) ...[
                    _ChipRow(
                      labels: [
                        for (final s in detailVm.seriesList) s.parameterName,
                      ],
                      selectedIndex: detailVm.selectedSeriesIndex,
                      onSelected: detailVm.selectSeries,
                    ),
                    const SizedBox(height: 20),
                  ],
                  if (detailVm.currentSeries case final series?
                      when detailVm.error == null &&
                          series.recentPoints.isNotEmpty) ...[
                    ReadingGauge(series: series),
                    const SizedBox(height: 24),
                  ],
                  if (liveStatus != null) ...[
                    _LiveMetricsCard(status: liveStatus),
                    const SizedBox(height: 28),
                  ],
                  Text(
                    'Riwayat dan pengolahan data',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  _PeriodPicker(
                    selected: detailVm.period,
                    onSelected: detailVm.selectPeriod,
                  ),
                  const SizedBox(height: 12),
                  StateSwitcher(
                    child: KeyedSubtree(
                      // Kunci per keadaan + periode + parameter: ganti periode
                      // atau parameter memudar silang, bukan garis yang
                      // melengkung dari data lama ke data baru (itu mengarang
                      // nilai antara).
                      key: ValueKey((
                        detailVm.isLoading,
                        detailVm.error,
                        detailVm.period,
                        detailVm.selectedSeriesIndex,
                      )),
                      child: _buildHistorySection(context, detailVm, lineColor),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistorySection(
    BuildContext context,
    SubsystemDetailProvider vm,
    Color lineColor,
  ) {
    final c = context.house;

    if (vm.isLoading) {
      return const LoadingSkeleton(
        padding: EdgeInsets.zero,
        blockHeights: [300, 160],
      );
    }
    if (vm.error != null) {
      return Card(
        child: ErrorRetry(message: vm.error!, onRetry: vm.loadHistory),
      );
    }

    final series = vm.currentSeries;
    if (series == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'Data historis belum tersedia untuk subsistem ini',
            style: TextStyle(color: c.textSecondary),
          ),
        ),
      );
    }

    final recentPoints = series.recentPoints;
    final bucketMinutes = vm.period.bucketMinutes;
    final bucketLabel = bucketMinutes < 120
        ? '$bucketMinutes menit'
        : '${(bucketMinutes / 60).toStringAsFixed(bucketMinutes % 60 == 0 ? 0 : 1).replaceAll('.', ',')} jam';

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
                  series.unit.isEmpty
                      ? series.parameterName
                      : '${series.parameterName} (${series.unit})',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (series.stats != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Rata-rata per $bucketLabel',
                    style: TextStyle(fontSize: 12, color: c.textMuted),
                  ),
                ],
                HistoryLineChart(
                  series: series,
                  period: vm.period,
                  color: lineColor,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 32),
        Text(
          'Statistik ${vm.period.label.toLowerCase()}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        StatsSummaryGrid(series: series),
        if (series.simulatedCount > 0) ...[
          const SizedBox(height: 8),
          Text(
            series.simulatedCount >= series.count
                ? 'Semua data periode ini adalah data demo/simulator, '
                      'bukan sensor.'
                : 'Termasuk ${series.simulatedCount} dari ${series.count} '
                      'data demo/simulator, bukan sensor.',
            style: TextStyle(fontSize: 12, color: c.textMuted),
          ),
        ],
        const SizedBox(height: 32),
        Text(
          '${recentPoints.length} pengukuran terakhir',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              for (var i = 0; i < recentPoints.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _formatTimestamp(recentPoints[i].timestamp),
                          style: TextStyle(
                            fontSize: 14,
                            color: c.textSecondary,
                            fontFeatures: tabularFigures,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${formatReading(recentPoints[i].value)} ${series.unit}'
                            .trim(),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: c.textPrimary,
                          fontFeatures: tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
                if (i < recentPoints.length - 1) const Divider(),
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

/// Label metrik terkini yang mengambang di atas foto header.
class _FloatingMetric extends StatelessWidget {
  final Metric metric;

  const _FloatingMetric({required this.metric});

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: c.surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${metric.value} ${metric.unit}'.trim(),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
              fontFeatures: tabularFigures,
            ),
          ),
          Text(
            metric.label,
            style: TextStyle(fontSize: 12, color: c.textMuted),
          ),
        ],
      ),
    );
  }
}

/// Filter periode wajib modul (1, 3, 7, 14, 30 hari) sebagai deretan kotak.
/// Selebar layar; pada teks besar bisa digulir mendatar.
class _PeriodPicker extends StatelessWidget {
  final HistoryPeriod selected;
  final ValueChanged<HistoryPeriod> onSelected;

  const _PeriodPicker({required this.selected, required this.onSelected});

  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    const periods = HistoryPeriod.values;
    return LayoutBuilder(
      builder: (context, constraints) {
        final fit =
            (constraints.maxWidth - _gap * (periods.length - 1)) /
            periods.length;
        final needed = MediaQuery.textScalerOf(context).scale(13) * 2.6 + 12;
        final width = fit > needed ? fit : needed;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final p in periods) ...[
                if (p != periods.first) const SizedBox(width: _gap),
                SizedBox(
                  width: width,
                  child: Semantics(
                    button: true,
                    selected: p == selected,
                    label: p.label,
                    excludeSemantics: true,
                    onTap: () => onSelected(p),
                    child: Material(
                      color: p == selected ? c.accent : c.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: c.hairline),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onSelected(p),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Column(
                            children: [
                              Text(
                                '${p.days}',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                  color: p == selected
                                      ? c.onAccent
                                      : c.textPrimary,
                                ),
                              ),
                              Text(
                                'hari',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: p == selected
                                      ? c.onAccent
                                      : c.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _LiveMetricsCard extends StatelessWidget {
  final SubsystemStatus status;

  const _LiveMetricsCard({required this.status});

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Kondisi terkini',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (status.hasAlert) ...[
                  const StatusChip(label: 'Bahaya', tone: LampTone.alert),
                  const SizedBox(width: 12),
                ],
                StatusChip.online(status.isOnline),
              ],
            ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                for (final m in status.metrics)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            m.label,
                            style: TextStyle(
                              fontSize: 14,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        ValueChange(
                          value: m.value,
                          alignment: AlignmentDirectional.centerEnd,
                          child: Text(
                            '${m.value} ${m.unit}'.trim(),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: c.textPrimary,
                              fontFeatures: tabularFigures,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Deretan pilihan parameter yang bisa digulir mendatar.
class _ChipRow extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const _ChipRow({
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            ChoiceChip(
              label: Text(labels[i]),
              selected: i == selectedIndex,
              onSelected: (_) => onSelected(i),
            ),
          ],
        ],
      ),
    );
  }
}

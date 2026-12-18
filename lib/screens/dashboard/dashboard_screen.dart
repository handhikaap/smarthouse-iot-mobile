import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/subsystem_status.dart';
import '../../providers/dashboard_provider.dart';
import '../../widgets/error_retry.dart';
import '../../widgets/alert_banner.dart';
import '../../widgets/motion_widgets.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/subsystem_card.dart';
import '../subsystem_detail/subsystem_detail_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DashboardProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart House 1'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: vm.refresh,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: StateSwitcher(child: _buildBody(context, vm)),
    );
  }

  Widget _buildBody(BuildContext context, DashboardProvider vm) {
    if (vm.isLoading) {
      return const LoadingSkeleton(
        key: ValueKey('loading'),
        blockHeights: [188, 32, 132, 172, 152, 132],
      );
    }
    if (vm.error != null && vm.subsystems.isEmpty) {
      return ErrorRetry(
        key: const ValueKey('error'),
        message: vm.error!,
        onRetry: vm.refresh,
      );
    }

    final c = context.house;

    void openDetail(SubsystemType type) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => SubsystemDetailScreen(type: type)),
      );
    }

    final lastUpdatedText = vm.lastUpdated != null
        ? _formatClock(vm.lastUpdated!)
        : '--:--:--';
    // Pembaruan terakhir gagal: angka di layar adalah salinan lama.
    final isStale = vm.error != null;

    return RefreshIndicator(
      key: const ValueKey('content'),
      onRefresh: vm.refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          RevealIf(
            visible: isStale,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: StaleDataBanner(
                message:
                    'Menampilkan data terakhir pukul $lastUpdatedText. '
                    'Mencoba lagi otomatis.',
                onRetry: vm.refresh,
              ),
            ),
          ),
          _HousePanel(
            subsystems: vm.subsystems,
            onlineCount: vm.onlineCount,
            lastUpdatedText: lastUpdatedText,
            isStale: isStale,
            onOpen: openDetail,
          ),
          RevealIf(
            visible: vm.alerts.isNotEmpty,
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: AlertBanner(
                titles: vm.alerts.map((s) => s.title).toList(),
              ),
            ),
          ),
          const SizedBox(height: 32),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('Subsistem', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(width: 12),
              // Expanded: pada teks besar petunjuk ini turun baris, tidak meluap.
              Expanded(
                child: Text(
                  'Ketuk untuk melihat grafik',
                  textAlign: TextAlign.end,
                  style: TextStyle(fontSize: 12, color: c.textMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final s in vm.subsystems) ...[
            SubsystemCard(status: s, onTap: () => openDetail(s.type)),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  String _formatClock(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
  }
}

/// Panel rumah: kalimat status di atas, lalu deretan lampu indikator
/// per subsistem seperti barisan MCB di kotak panel listrik.
class _HousePanel extends StatelessWidget {
  final List<SubsystemStatus> subsystems;
  final int onlineCount;
  final String lastUpdatedText;
  final bool isStale;
  final ValueChanged<SubsystemType> onOpen;

  const _HousePanel({
    required this.subsystems,
    required this.onlineCount,
    required this.lastUpdatedText,
    required this.isStale,
    required this.onOpen,
  });

  String get _headline {
    final alerts = subsystems.where((s) => s.hasAlert).toList();
    if (alerts.isNotEmpty) {
      return '${alerts.map((s) => s.title).join(', ')} perlu dicek';
    }
    final offline = subsystems.length - onlineCount;
    if (offline > 0) return '$offline subsistem offline';
    return 'Semua sistem normal';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    final hasAlert = subsystems.any((s) => s.hasAlert);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: c.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ValueChange(
                  value: _headline,
                  child: AnimatedDefaultTextStyle(
                    duration: context.motion.micro,
                    style: TextStyle(
                      fontSize: 24,
                      height: 1.2,
                      fontWeight: FontWeight.w500,
                      color: hasAlert ? c.negative : c.textPrimary,
                    ),
                    child: Text(_headline),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$onlineCount dari ${subsystems.length} online · '
                  'diperbarui $lastUpdatedText',
                  style: TextStyle(
                    fontSize: 13,
                    color: isStale ? c.caution : c.textMuted,
                    fontFeatures: tabularFigures,
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          LayoutBuilder(
            builder: (context, constraints) {
              // Teks diperbesar (aksesibilitas): 4 kolom tidak muat dan nama
              // terpotong, jadi lampu disusun 2×2. Lebar perlu ≈ "Keamanan".
              final needed =
                  MediaQuery.textScalerOf(context).scale(13) * 4.6 + 16;
              final perRow = constraints.maxWidth / 4 >= needed ? 4 : 2;
              return Column(
                children: [
                  for (var r = 0; r < subsystems.length; r += perRow) ...[
                    if (r > 0) const Divider(),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = r; i < r + perRow; i++) ...[
                            if (i > r) const VerticalDivider(width: 1),
                            Expanded(
                              child: i < subsystems.length
                                  ? _LampCell(
                                      status: subsystems[i],
                                      onTap: () => onOpen(subsystems[i].type),
                                    )
                                  : const SizedBox(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _LampCell extends StatelessWidget {
  final SubsystemStatus status;
  final VoidCallback onTap;

  const _LampCell({required this.status, required this.onTap});

  String get _shortName => switch (status.type) {
    SubsystemType.parking => 'Parkir',
    SubsystemType.laundryLight => 'Jemuran',
    SubsystemType.safety => 'Keamanan',
    SubsystemType.energy => 'Energi',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    final tone = status.hasAlert
        ? LampTone.alert
        : (status.isOnline ? LampTone.on : LampTone.off);
    final stateText = status.hasAlert
        ? 'Bahaya'
        : (status.isOnline ? 'Online' : 'Offline');

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
        child: Column(
          children: [
            IndicatorLamp(tone: tone, size: 10),
            const SizedBox(height: 8),
            Text(
              _shortName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            ValueChange(
              value: stateText,
              alignment: Alignment.center,
              child: Text(
                stateText,
                style: TextStyle(
                  fontSize: 12,
                  color: tone == LampTone.alert ? c.negative : c.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

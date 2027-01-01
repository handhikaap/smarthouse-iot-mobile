import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_images.dart';
import '../../core/theme/app_theme.dart';
import '../../models/subsystem_status.dart';
import '../../providers/dashboard_provider.dart';
import '../../widgets/error_retry.dart';
import '../../widgets/alert_banner.dart';
import '../../widgets/metric_tile.dart';
import '../../widgets/motion_widgets.dart';
import '../../widgets/photo_header.dart';
import '../../widgets/subsystem_card.dart';
import '../../widgets/two_column_grid.dart';
import '../subsystem_detail/subsystem_detail_screen.dart';

class DashboardScreen extends StatelessWidget {
  /// Diisi [HomeShell]; tanpa ini kepala halaman menampilkan nama aplikasi.
  final String? userName;
  final String? userInitials;
  final int unreadCount;
  final VoidCallback? onOpenNotifications;

  const DashboardScreen({
    super.key,
    this.userName,
    this.userInitials,
    this.unreadCount = 0,
    this.onOpenNotifications,
  });

  /// Metrik utama menurut urutan prioritas. Hanya 4 pertama yang benar-benar
  /// dikirim perangkat yang tampil (mis. suhu tidak ada bila memakai sensor
  /// hujan); sisanya tetap ada di kartu subsistem.
  static const _headlineMetrics = [
    (SubsystemType.laundryLight, 'Suhu', Icons.thermostat_rounded),
    (SubsystemType.laundryLight, 'Kelembapan', Icons.water_drop_rounded),
    (SubsystemType.safety, 'Gas', Icons.air_rounded),
    (SubsystemType.energy, 'Baterai', Icons.battery_charging_full_rounded),
    (SubsystemType.laundryLight, 'Cuaca', Icons.cloud_outlined),
    (SubsystemType.energy, 'Tegangan panel', Icons.solar_power_outlined),
    (SubsystemType.parking, 'Slot', Icons.garage_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DashboardProvider>();

    return Scaffold(body: StateSwitcher(child: _buildBody(context, vm)));
  }

  Widget _buildBody(BuildContext context, DashboardProvider vm) {
    if (vm.isLoading) {
      return const LoadingSkeleton(
        key: ValueKey('loading'),
        padding: EdgeInsets.fromLTRB(16, 56, 16, 32),
        blockHeights: [240, 116, 108, 108, 132],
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

    final tiles = <Widget>[];
    for (final (type, label, icon) in _headlineMetrics) {
      final status = vm.subsystems.where((s) => s.type == type).firstOrNull;
      final metric = status?.metrics.where((m) => m.label == label).firstOrNull;
      if (status == null || metric == null || tiles.length == 4) continue;
      tiles.add(
        MetricTile(
          metric: metric,
          icon: icon,
          color: status.hasAlert
              ? c.negative
              : switch (label) {
                  'Suhu' => c.caution,
                  'Kelembapan' || 'Cuaca' => c.info,
                  _ => c.accent,
                },
          trend: vm.trendOf(type, label),
          onTap: () => openDetail(type),
        ),
      );
    }
    final topInset = MediaQuery.paddingOf(context).top;

    return Stack(
      key: const ValueKey('content'),
      children: [
        RefreshIndicator(
          edgeOffset: topInset,
          onRefresh: vm.refresh,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              PhotoHeader(
                image: AppImages.home,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, topInset + 12, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Greeting(
                        userName: userName,
                        userInitials: userInitials,
                        unreadCount: unreadCount,
                        onOpenNotifications: onOpenNotifications,
                        onRefresh: vm.refresh,
                      ),
                      const SizedBox(height: 120),
                      _HouseStatusCard(
                        subsystems: vm.subsystems,
                        onlineCount: vm.onlineCount,
                        lastUpdatedText: lastUpdatedText,
                        isStale: isStale,
                        onOpen: openDetail,
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    RevealIf(
                      visible: isStale,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: StaleDataBanner(
                          message:
                              'Menampilkan data terakhir pukul '
                              '$lastUpdatedText. Mencoba lagi otomatis.',
                          onRetry: vm.refresh,
                        ),
                      ),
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
                    const SizedBox(height: 12),
                    TwoColumnGrid(children: tiles),
                    const SizedBox(height: 28),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          'Subsistem',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(width: 12),
                        // Expanded: pada teks besar petunjuk ini turun baris,
                        // tidak meluap.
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
              ),
            ],
          ),
        ),
        // Tanpa AppBar, isi yang digulir lewat di belakang jam dan sinyal.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: topInset,
          child: IgnorePointer(
            child: ColoredBox(color: c.canvas.withValues(alpha: 0.85)),
          ),
        ),
      ],
    );
  }

  String _formatClock(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
  }
}

/// Bagian atas Beranda: sapaan, tombol, dan kalimat pembuka di atas foto.
class _Greeting extends StatelessWidget {
  final String? userName;
  final String? userInitials;
  final int unreadCount;
  final VoidCallback? onOpenNotifications;
  final VoidCallback onRefresh;

  const _Greeting({
    required this.userName,
    required this.userInitials,
    required this.unreadCount,
    required this.onOpenNotifications,
    required this.onRefresh,
  });

  static String _greetingAt(int hour) => switch (hour) {
    >= 4 && < 11 => 'Selamat pagi',
    >= 11 && < 15 => 'Selamat siang',
    >= 15 && < 18 => 'Selamat sore',
    _ => 'Selamat malam',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (userInitials != null) ...[
              ExcludeSemantics(
                child: CircleAvatar(
                  radius: 22,
                  backgroundColor: c.accent,
                  foregroundColor: c.onAccent,
                  child: Text(
                    userInitials!,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _greetingAt(DateTime.now().hour),
                    style: TextStyle(fontSize: 13, color: c.textSecondary),
                  ),
                  Text(
                    userName ?? 'Smart House 1',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Muat ulang',
              style: roundIconStyle(context),
              icon: const Icon(Icons.refresh_rounded),
              onPressed: onRefresh,
            ),
            if (onOpenNotifications != null) ...[
              const SizedBox(width: 8),
              IconButton(
                tooltip: unreadCount > 0
                    ? '$unreadCount notifikasi belum dibaca'
                    : 'Buka notifikasi',
                style: roundIconStyle(context),
                icon: Badge(
                  isLabelVisible: unreadCount > 0,
                  child: const Icon(Icons.notifications_outlined),
                ),
                onPressed: onOpenNotifications,
              ),
            ],
          ],
        ),
        const SizedBox(height: 28),
        Text(
          'Rumahmu dalam\nsatu genggaman',
          style: TextStyle(
            fontSize: 28,
            height: 1.15,
            fontWeight: FontWeight.w600,
            color: c.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Pantau sensor dan kendalikan\nperangkat dari mana saja.',
          style: TextStyle(fontSize: 15, height: 1.4, color: c.textSecondary),
        ),
      ],
    );
  }
}

/// Kondisi rumah dalam satu kalimat, dengan batang subsistem yang online.
/// Bila ada yang bermasalah, kartu ini membuka subsistem tersebut.
class _HouseStatusCard extends StatelessWidget {
  final List<SubsystemStatus> subsystems;
  final int onlineCount;
  final String lastUpdatedText;
  final bool isStale;
  final ValueChanged<SubsystemType> onOpen;

  const _HouseStatusCard({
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
    final problems = subsystems
        .where((s) => hasAlert ? s.hasAlert : !s.isOnline)
        .toList();
    final color = hasAlert
        ? c.negative
        : (problems.isNotEmpty ? c.caution : c.accent);
    // Lebih dari satu masalah: tujuannya tidak jelas, pilih dari daftar subsistem.
    final target = problems.length == 1 ? problems.single : null;

    return Card(
      child: InkWell(
        onTap: target == null ? null : () => onOpen(target.type),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    problems.isEmpty
                        ? Icons.eco_rounded
                        : Icons.warning_amber_rounded,
                    size: 34,
                    color: color,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kondisi rumah',
                          style: TextStyle(fontSize: 13, color: c.textMuted),
                        ),
                        const SizedBox(height: 2),
                        ValueChange(
                          value: _headline,
                          child: Text(
                            _headline,
                            style: TextStyle(
                              fontSize: 20,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                              color: hasAlert ? c.negative : c.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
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
                  if (target != null)
                    Icon(Icons.chevron_right_rounded, color: c.textPrimary),
                ],
              ),
              // Bilah kosong hanya terlihat seperti garis nyasar.
              if (onlineCount > 0) ...[
                const SizedBox(height: 14),
                LevelBar(
                  fraction: onlineCount / subsystems.length,
                  color: color,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

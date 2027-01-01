import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_images.dart';
import '../../core/theme/app_theme.dart';
import '../../models/device_control.dart';
import '../../models/subsystem_status.dart';
import '../../providers/control_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/control_log_tile.dart';
import '../../widgets/device_control_card.dart';
import '../../widgets/device_tile.dart';
import '../../widgets/error_retry.dart';
import '../../widgets/motion_widgets.dart';
import '../../widgets/photo_header.dart';
import '../../widgets/two_column_grid.dart';
import '../subsystem_detail/subsystem_detail_screen.dart';

/// Halaman Controlling Perangkat & Riwayat Perintah.
class ControlScreen extends StatelessWidget {
  const ControlScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ControlProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kontrol'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            style: roundIconStyle(context),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: vm.loadAll,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: StateSwitcher(child: _buildBody(context, vm)),
    );
  }

  Widget _buildBody(BuildContext context, ControlProvider vm) {
    // Muat ulang dengan perangkat sudah tampil: tetap tampilkan isi, jangan
    // kembali ke kerangka (status perangkat jangan sampai "hilang" sesaat).
    if (vm.isLoading && vm.devices.isEmpty) {
      return const LoadingSkeleton(
        key: ValueKey('loading'),
        blockHeights: [44, 200, 200, 96],
      );
    }
    if (vm.error != null && vm.devices.isEmpty) {
      return ErrorRetry(
        key: const ValueKey('error'),
        message: vm.error!,
        onRetry: vm.loadAll,
      );
    }

    final c = context.house;

    return RefreshIndicator(
      key: const ValueKey('content'),
      onRefresh: vm.loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          RevealIf(
            visible: vm.error != null,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: StaleDataBanner(
                message:
                    'Status perangkat di bawah mungkin bukan yang terbaru.',
                onRetry: vm.loadAll,
              ),
            ),
          ),
          _DeviceGrid(
            devices: vm.devices,
            tileBuilder: (device) => DeviceTile(
              device: device,
              phase: vm.phaseOf(device.id),
              onOpen: () => _openDeviceSheet(context, device.id),
              onTriggerAction: (targetActive) =>
                  _handleManualAction(context, vm, device, targetActive),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Aksi manual akan mematikan mode otomatis perangkat tersebut',
            style: TextStyle(fontSize: 13, height: 1.4, color: c.textSecondary),
          ),
          const SizedBox(height: 16),
          const _EnergyBanner(),
          const SizedBox(height: 28),
          Text(
            'Riwayat perintah',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          if (vm.logs.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Belum ada riwayat perintah',
                  style: TextStyle(color: c.textSecondary),
                ),
              ),
            )
          else
            Card(
              child: AnimatedSize(
                duration: context.motion.layout,
                curve: HouseMotion.standard,
                alignment: Alignment.topCenter,
                child: Column(
                  children: [
                    for (var i = 0; i < vm.logs.length; i++) ...[
                      ControlLogTile(log: vm.logs[i]),
                      if (i < vm.logs.length - 1) const Divider(),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Mode otomatis dan aksi lengkap satu perangkat. Panel ditutup saat perintah
  /// dikirim: tahap dan hasilnya tampil di kartu dan snackbar di belakangnya.
  void _openDeviceSheet(BuildContext context, ControlDeviceId id) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetCtx) => Consumer<ControlProvider>(
        builder: (_, vm, _) {
          final device = vm.devices.where((d) => d.id == id).firstOrNull;
          if (device == null) return const SizedBox.shrink();
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: DeviceControlCard(
                device: device,
                phase: vm.phaseOf(id),
                onToggleAutoMode: (nextAuto) {
                  Navigator.pop(sheetCtx);
                  _handleAutoToggle(context, vm, device, nextAuto);
                },
                onTriggerAction: (targetActive) {
                  Navigator.pop(sheetCtx);
                  _handleManualAction(context, vm, device, targetActive);
                },
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _handleAutoToggle(
    BuildContext context,
    ControlProvider vm,
    ControllableDevice device,
    bool nextAuto,
  ) async {
    final failure = await vm.executeCommand(
      device: device,
      targetAutoMode: nextAuto,
    );
    if (!context.mounted) return;
    _afterCommand(
      context,
      device,
      failure,
      '${device.name}: ${nextAuto ? 'mode otomatis' : 'mode manual'} '
      'dikonfirmasi perangkat',
    );
  }

  Future<void> _handleManualAction(
    BuildContext context,
    ControlProvider vm,
    ControllableDevice device,
    bool targetActive,
  ) async {
    final actionText = targetActive
        ? device.actionOnLabel
        : device.actionOffLabel;

    if (device.requiresConfirmation) {
      final confirmed = await _confirmSafetyDialog(
        context,
        deviceName: device.name,
        actionText: actionText,
        wasAuto: device.isAutoMode,
      );
      if (confirmed != true || !context.mounted) return;
    }

    final failure = await vm.executeCommand(
      device: device,
      targetActive: targetActive,
    );
    if (!context.mounted) return;
    _afterCommand(
      context,
      device,
      failure,
      '${device.name}: $actionText dikonfirmasi perangkat',
    );
  }

  void _afterCommand(
    BuildContext context,
    ControllableDevice device,
    CommandFailure? failure,
    String successMsg,
  ) {
    if (failure == null) {
      HouseHaptics.confirmed();
    } else {
      HouseHaptics.failed();
    }
    // Segarkan juga Dashboard dan Notifikasi agar status langsung sinkron.
    context.read<DashboardProvider>().refresh();
    context.read<NotificationProvider>().refresh();

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            failure == null
                ? successMsg
                : '${device.name} · ${failure.kind.label}. ${failure.message}',
          ),
          // Pesan gagal lebih panjang dan perlu dibaca sampai habis.
          duration: Duration(seconds: failure == null ? 2 : 5),
        ),
      );
  }

  Future<bool?> _confirmSafetyDialog(
    BuildContext context, {
    required String deviceName,
    required String actionText,
    required bool wasAuto,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Konfirmasi perintah'),
        content: Text(
          'Jalankan "$actionText" pada $deviceName?'
          '${wasAuto ? '\n\nPerangkat juga akan berpindah ke Mode Manual.' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Jalankan'),
          ),
        ],
      ),
    );
  }
}

/// Grid perangkat dengan filter per subsistem.
class _DeviceGrid extends StatefulWidget {
  final List<ControllableDevice> devices;
  final Widget Function(ControllableDevice device) tileBuilder;

  const _DeviceGrid({required this.devices, required this.tileBuilder});

  @override
  State<_DeviceGrid> createState() => _DeviceGridState();
}

class _DeviceGridState extends State<_DeviceGrid> {
  /// null = semua perangkat.
  String? _subsystem;

  @override
  Widget build(BuildContext context) {
    final subsystems = {for (final d in widget.devices) d.subsystemTitle};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final title in [null, ...subsystems]) ...[
                if (title != null) const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(title ?? 'Semua'),
                  selected: _subsystem == title,
                  onSelected: (_) => setState(() => _subsystem = title),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        TwoColumnGrid(
          children: [
            for (final d in widget.devices)
              if (_subsystem == null || d.subsystemTitle == _subsystem)
                KeyedSubtree(key: ValueKey(d.id), child: widget.tileBuilder(d)),
          ],
        ),
      ],
    );
  }
}

/// Pintasan ke detail Energi (subsistem tanpa aktuator, jadi tidak ada di grid).
class _EnergyBanner extends StatelessWidget {
  const _EnergyBanner();

  @override
  Widget build(BuildContext context) {
    // Teks putih selalu di atas lapisan hijau tua, sama di kedua tema.
    const ink = Color(0xFFFFFFFF);
    const shade = Color(0xFF12351A);
    return Card(
      child: Ink(
        decoration: BoxDecoration(
          image: DecorationImage(
            image: const AssetImage(AppImages.energy),
            fit: BoxFit.cover,
            colorFilter: ColorFilter.mode(
              shade.withValues(alpha: 0.76),
              BlendMode.srcOver,
            ),
          ),
        ),
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  const SubsystemDetailScreen(type: SubsystemType.energy),
            ),
          ),
          child: const Padding(
            padding: EdgeInsets.all(18),
            child: Row(
              children: [
                Icon(Icons.eco_rounded, size: 34, color: ink),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hemat energi dengan surya',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Lihat baterai dan tegangan panel',
                        style: TextStyle(fontSize: 13, color: ink),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8),
                Icon(Icons.chevron_right_rounded, color: ink),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/device_control.dart';
import '../../providers/control_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/control_log_tile.dart';
import '../../widgets/device_control_card.dart';
import '../../widgets/error_retry.dart';
import '../../widgets/motion_widgets.dart';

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
            icon: const Icon(Icons.refresh_rounded),
            onPressed: vm.loadAll,
          ),
          const SizedBox(width: 4),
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
        blockHeights: [40, 196, 196, 196, 196],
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
          Text('Perangkat', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Aksi manual akan mematikan mode otomatis perangkat tersebut',
            style: TextStyle(fontSize: 13, height: 1.4, color: c.textSecondary),
          ),
          const SizedBox(height: 12),
          for (final device in vm.devices) ...[
            DeviceControlCard(
              device: device,
              phase: vm.phaseOf(device.id),
              onToggleAutoMode: (nextAuto) =>
                  _handleAutoToggle(context, vm, device, nextAuto),
              onTriggerAction: (targetActive) =>
                  _handleManualAction(context, vm, device, targetActive),
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 20),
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

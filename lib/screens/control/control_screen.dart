import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/device_control.dart';
import '../../providers/control_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/control_log_tile.dart';
import '../../widgets/device_control_card.dart';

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
      body: _buildBody(context, vm),
    );
  }

  Widget _buildBody(BuildContext context, ControlProvider vm) {
    if (vm.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (vm.error != null && vm.devices.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(vm.error!),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: vm.loadAll,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }

    final c = context.house;

    return RefreshIndicator(
      onRefresh: vm.loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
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
              isBusy: vm.isDeviceBusy(device.id),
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
              child: Column(
                children: [
                  for (var i = 0; i < vm.logs.length; i++) ...[
                    ControlLogTile(log: vm.logs[i]),
                    if (i < vm.logs.length - 1) const Divider(),
                  ],
                ],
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
    final ok = await vm.executeCommand(
      device: device,
      targetAutoMode: nextAuto,
    );
    if (!context.mounted) return;
    _afterCommand(context, ok, '${device.name}: mode diperbarui');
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

    final ok = await vm.executeCommand(
      device: device,
      targetActive: targetActive,
    );
    if (!context.mounted) return;
    _afterCommand(context, ok, '${device.name}: $actionText berhasil');
  }

  void _afterCommand(BuildContext context, bool ok, String successMsg) {
    // Segarkan juga Dashboard dan Notifikasi agar status langsung sinkron.
    context.read<DashboardProvider>().refresh();
    context.read<NotificationProvider>().refresh();

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(ok ? successMsg : 'Gagal mengirim perintah'),
          duration: const Duration(seconds: 2),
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

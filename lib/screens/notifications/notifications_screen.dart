import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/notification_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/notification_tile.dart';
import '../subsystem_detail/subsystem_detail_screen.dart';

/// Halaman daftar Notifikasi & Peringatan Sistem, dilengkapi sakelar ON/OFF cepat.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<NotificationProvider>();
    final settings = context.watch<SettingsProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        actions: [
          if (settings.alertsEnabled && vm.unreadCount > 0)
            TextButton(
              onPressed: vm.markAllAsRead,
              child: const Text('Dibaca Semua'),
            ),
          if (settings.alertsEnabled)
            IconButton(
              tooltip: 'Muat ulang',
              icon: const Icon(Icons.refresh),
              onPressed: vm.refresh,
            ),
        ],
      ),
      body: _buildBody(context, vm, settings),
    );
  }

  Widget _buildBody(
    BuildContext context,
    NotificationProvider vm,
    SettingsProvider settings,
  ) {
    if (vm.isLoading && settings.alertsEnabled) {
      return const Center(child: CircularProgressIndicator());
    }
    if (vm.error != null && vm.notifications.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(vm.error!),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: vm.refresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      );
    }

    final items = vm.notifications;

    return RefreshIndicator(
      onRefresh: vm.refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: SwitchListTile(
              secondary: Icon(
                settings.alertsEnabled
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
              ),
              title: Text(
                settings.alertsEnabled
                    ? 'Notifikasi Aktif'
                    : 'Notifikasi Dinonaktifkan',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                settings.alertsEnabled
                    ? 'Peringatan bahaya & badge merah aktif'
                    : 'Mode senyap: peringatan baru dijeda sementara',
              ),
              value: settings.alertsEnabled,
              onChanged: settings.setAlertsEnabled,
            ),
          ),
          const SizedBox(height: 12),
          if (!settings.alertsEnabled)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      Icons.notifications_paused_outlined,
                      size: 44,
                      color: Colors.grey[500],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Notifikasi sedang dimatikan.',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Aktifkan sakelar di atas jika ingin menerima peringatan sensor lagi.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else ...[
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Semua'),
                  selected: !vm.onlyUnread,
                  onSelected: (_) => vm.setOnlyUnread(false),
                ),
                ChoiceChip(
                  label: Text('Belum Dibaca (${vm.unreadCount})'),
                  selected: vm.onlyUnread,
                  onSelected: (_) => vm.setOnlyUnread(true),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(
                        Icons.notifications_none,
                        size: 40,
                        color: Colors.grey[500],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        vm.onlyUnread
                            ? 'Tidak ada notifikasi yang belum dibaca.'
                            : 'Belum ada riwayat notifikasi.',
                      ),
                    ],
                  ),
                ),
              )
            else
              for (final item in items) ...[
                NotificationTile(
                  notification: item,
                  onTap: () {
                    vm.markAsRead(item.id);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            SubsystemDetailScreen(type: item.subsystemType),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),
              ],
          ],
        ],
      ),
    );
  }
}

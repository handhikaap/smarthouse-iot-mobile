import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/notification_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/notification_tile.dart';
import '../../widgets/error_retry.dart';
import '../../widgets/motion_widgets.dart';
import '../subsystem_detail/subsystem_detail_screen.dart';

/// Halaman daftar Notifikasi & Peringatan Sistem, dilengkapi sakelar ON/OFF cepat.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<NotificationProvider>();
    final settings = context.watch<SettingsProvider>();

    return Scaffold(
      // Tanpa tombol muat ulang: daftar diperbarui tiap 5 detik dan bisa ditarik.
      appBar: AppBar(title: const Text('Notifikasi')),
      body: StateSwitcher(child: _buildBody(context, vm, settings)),
    );
  }

  Widget _buildBody(
    BuildContext context,
    NotificationProvider vm,
    SettingsProvider settings,
  ) {
    if (vm.isLoading) {
      return const LoadingSkeleton(
        key: ValueKey('loading'),
        blockHeights: [72, 36, 112, 112, 112],
      );
    }
    if (vm.error != null && vm.notifications.isEmpty) {
      return ErrorRetry(
        key: const ValueKey('error'),
        message: vm.error!,
        onRetry: vm.refresh,
      );
    }

    final c = context.house;
    final items = vm.notifications;

    Widget emptyState(IconData icon, String title, [String? body]) => Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          children: [
            Icon(icon, size: 32, color: c.textMuted),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: c.textPrimary,
              ),
            ),
            if (body != null) ...[
              const SizedBox(height: 4),
              Text(
                body,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: c.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );

    // Bagian atas tetap; kartu notifikasi (sampai 100) dibangun saat terlihat.
    final header = <Widget>[
      // Pembaruan terakhir gagal: daftar di bawah salinan lama, jangan
      // terlihat seperti tidak ada peringatan baru.
      RevealIf(
        visible: vm.error != null,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: StaleDataBanner(
            message:
                'Daftar di bawah mungkin bukan yang terbaru. '
                'Mencoba lagi otomatis.',
            onRetry: vm.refresh,
          ),
        ),
      ),
      Card(
        child: SwitchListTile(
          secondary: Icon(
            settings.alertsEnabled
                ? Icons.notifications_active_outlined
                : Icons.notifications_off_outlined,
          ),
          title: Text(
            settings.alertsEnabled ? 'Notifikasi aktif' : 'Notifikasi mati',
          ),
          // Senyap hanya mematikan status bar & badge; riwayat tetap tampil.
          subtitle: Text(
            settings.alertsEnabled
                ? 'Peringatan bahaya dan badge merah aktif'
                : 'Mode senyap: tanpa notifikasi status bar dan badge',
          ),
          value: settings.alertsEnabled,
          onChanged: settings.setAlertsEnabled,
        ),
      ),
      const SizedBox(height: 20),
      // Wrap: pada teks besar chip dan tombol turun baris, tidak meluap.
      // "Tandai dibaca" di sini, bukan di AppBar yang sempit.
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ChoiceChip(
            label: const Text('Semua'),
            selected: !vm.onlyUnread,
            onSelected: (_) => vm.setOnlyUnread(false),
          ),
          ChoiceChip(
            label: Text('Belum dibaca · ${vm.unreadCount}'),
            selected: vm.onlyUnread,
            onSelected: (_) => vm.setOnlyUnread(true),
          ),
          if (vm.unreadCount > 0)
            TextButton(
              onPressed: () => _markAllWithUndo(context, vm),
              child: const Text('Tandai dibaca'),
            ),
        ],
      ),
      const SizedBox(height: 12),
      if (items.isEmpty)
        emptyState(
          Icons.notifications_none_rounded,
          vm.onlyUnread
              ? 'Semua notifikasi sudah dibaca'
              : 'Belum ada notifikasi',
        ),
    ];

    return RefreshIndicator(
      key: const ValueKey('content'),
      onRefresh: vm.refresh,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        itemCount: header.length + items.length,
        itemBuilder: (context, i) {
          if (i < header.length) return header[i];
          final item = items[i - header.length];
          return Padding(
            key: ValueKey(item.id),
            padding: const EdgeInsets.only(bottom: 8),
            child: NotificationTile(
              notification: item,
              onTap: () async {
                // Diambil sebelum pindah halaman: pesan gagal tetap tampil
                // di halaman detail.
                final messenger = ScaffoldMessenger.of(context);
                final marked = vm.markAsRead(item.id);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        SubsystemDetailScreen(type: item.subsystemType),
                  ),
                );
                if (!await marked) {
                  _showSnack(
                    messenger,
                    'Gagal menandai dibaca. Periksa koneksi.',
                  );
                }
              },
            ),
          );
        },
      ),
    );
  }

  /// Tandai semua dibaca, lalu beri kesempatan "Batalkan" lewat snackbar.
  Future<void> _markAllWithUndo(
    BuildContext context,
    NotificationProvider vm,
  ) async {
    final ids = {
      for (final n in vm.notifications)
        if (!n.isRead) n.id,
    };
    final messenger = ScaffoldMessenger.of(context);
    if (!await vm.markAllAsRead()) {
      _showSnack(messenger, 'Gagal menandai dibaca. Periksa koneksi.');
      return;
    }
    _showSnack(
      messenger,
      '${ids.length} notifikasi ditandai dibaca',
      action: SnackBarAction(
        label: 'Batalkan',
        onPressed: () async {
          if (!await vm.markUnread(ids)) {
            _showSnack(messenger, 'Gagal membatalkan. Periksa koneksi.');
          }
        },
      ),
    );
  }

  void _showSnack(
    ScaffoldMessengerState messenger,
    String text, {
    SnackBarAction? action,
  }) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), action: action));
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config/supabase_config.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';

/// Halaman Pengaturan: profil, koneksi, preferensi, dan info proyek.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final settings = context.watch<SettingsProvider>();
    final user = auth.user;
    final c = context.house;

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (user != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: c.raised,
                      foregroundColor: c.textPrimary,
                      child: Text(
                        user.initials,
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${user.email} · ${user.role}',
                            style: TextStyle(
                              fontSize: 13,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
          const _SectionLabel(text: 'Koneksi backend'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.dns_outlined),
              title: const Text('Alamat server API'),
              subtitle: Text(settings.serverBaseUrl),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => _editServerUrl(context, settings),
            ),
          ),
          const SizedBox(height: 32),
          const _SectionLabel(text: 'Preferensi'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.dark_mode_outlined),
                  title: const Text('Tema'),
                  // Wrap: pada teks besar chip turun baris, tidak meluap.
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final (mode, label) in const [
                          (ThemeMode.system, 'Sistem'),
                          (ThemeMode.light, 'Terang'),
                          (ThemeMode.dark, 'Gelap'),
                        ])
                          ChoiceChip(
                            label: Text(label),
                            selected: settings.themeMode == mode,
                            onSelected: (_) => settings.setThemeMode(mode),
                          ),
                      ],
                    ),
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: const Text('Peringatan notifikasi'),
                  subtitle: const Text(
                    'Peringatan gas, api, dan baterai rendah',
                  ),
                  value: settings.alertsEnabled,
                  onChanged: settings.setAlertsEnabled,
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          const _SectionLabel(text: 'Tentang proyek'),
          Card(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.home_work_outlined),
                  title: Text('Smart House 1 · Kelompok 4'),
                  subtitle: Text(
                    'Praktikum Pemrograman IoT · Informatika ITENAS',
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.storage_outlined),
                  title: const Text('Sumber data'),
                  subtitle: Text(
                    SupabaseConfig.isConfigured
                        ? 'Supabase, data langsung dari perangkat'
                        : 'Data simulasi, Supabase belum dikonfigurasi',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          OutlinedButton.icon(
            onPressed: () => _confirmLogout(context, auth),
            style: OutlinedButton.styleFrom(
              foregroundColor: c.negative,
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Keluar'),
          ),
        ],
      ),
    );
  }

  Future<void> _editServerUrl(
    BuildContext context,
    SettingsProvider settings,
  ) async {
    final controller = TextEditingController(text: settings.serverBaseUrl);
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: const Text('Alamat server API'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: 'Base URL',
              hintText: 'http://192.168.1.100:8000/api',
              errorText: errorText,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                final ok = settings.updateServerUrl(controller.text);
                if (!ok) {
                  setDialogState(
                    () => errorText = 'Gunakan awalan http:// atau https://',
                  );
                  return;
                }
                Navigator.pop(dialogCtx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Alamat server berhasil diperbarui'),
                    duration: Duration(seconds: 2),
                  ),
                );
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
  }

  Future<void> _confirmLogout(BuildContext context, AuthProvider auth) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text('Kamu perlu masuk lagi untuk memantau rumah'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: dialogCtx.house.negative,
              foregroundColor: dialogCtx.house.onNegative,
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await auth.logout();
    }
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: context.house.textSecondary,
        ),
      ),
    );
  }
}

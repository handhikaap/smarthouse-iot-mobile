import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_images.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/motion_widgets.dart';
import '../../widgets/photo_header.dart';

/// Halaman masuk akun dan konfigurasi alamat server.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController(text: 'admin@smarthouse.id');
  final _passwordController = TextEditingController(text: '123456');
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await context.read<AuthProvider>().login(
      email: _emailController.text,
      password: _passwordController.text,
    );
  }

  Future<void> _openServerDialog() async {
    final settings = context.read<SettingsProvider>();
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
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final serverUrl = context.select<SettingsProvider, String>(
      (s) => s.serverBaseUrl,
    );
    final c = context.house;
    final photoSpace = MediaQuery.sizeOf(context).height * 0.24;

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            PhotoHeader(
              image: AppImages.home,
              photoSpace: photoSpace,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(24, 32, 24, photoSpace),
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: c.accent,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Icon(
                            Icons.eco_rounded,
                            size: 36,
                            color: c.onAccent,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Smart House 1',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 30,
                            height: 1.15,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Pantau dan kendalikan rumah Kelompok 4',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Container(
              constraints: const BoxConstraints(maxWidth: 448),
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autocorrect: false,
                              decoration: const InputDecoration(
                                labelText: 'Email',
                                prefixIcon: Icon(Icons.email_outlined),
                              ),
                              onChanged: (_) => auth.clearError(),
                              validator: (val) {
                                final text = val?.trim() ?? '';
                                if (text.isEmpty || !text.contains('@')) {
                                  return 'Masukkan alamat email yang valid';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  tooltip: _obscurePassword
                                      ? 'Tampilkan password'
                                      : 'Sembunyikan password',
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () {
                                    setState(
                                      () =>
                                          _obscurePassword = !_obscurePassword,
                                    );
                                  },
                                ),
                              ),
                              onChanged: (_) => auth.clearError(),
                              onFieldSubmitted: (_) => _submit(),
                              validator: (val) {
                                if ((val ?? '').length < 6) {
                                  return 'Password minimal 6 karakter';
                                }
                                return null;
                              },
                            ),
                            RevealIf(
                              visible: auth.error != null,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Semantics(
                                  liveRegion: true,
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.negative.withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Text(
                                      auth.error ?? '',
                                      style: TextStyle(
                                        color: c.negative,
                                        fontWeight: FontWeight.w500,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            SizedBox(
                              height: 48,
                              child: FilledButton(
                                onPressed: auth.isLoading ? null : _submit,
                                child: StateSwitcher(
                                  child: auth.isLoading
                                      ? SizedBox(
                                          key: const ValueKey('busy'),
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: c.textMuted,
                                          ),
                                        )
                                      : const Text(
                                          'Masuk',
                                          key: ValueKey('idle'),
                                        ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: TextButton.icon(
                      onPressed: _openServerDialog,
                      style: TextButton.styleFrom(
                        foregroundColor: c.textMuted,
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontFeatures: tabularFigures,
                        ),
                      ),
                      icon: const Icon(Icons.dns_outlined, size: 16),
                      label: Text(serverUrl, overflow: TextOverflow.ellipsis),
                    ),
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

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/supabase_config.dart';
import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/control_provider.dart';
import 'providers/dashboard_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/home/home_shell.dart';
import 'services/mock_smart_house_service.dart';
import 'services/smart_house_service.dart';
import 'services/supabase_smart_house_service.dart';

class SmartHouseApp extends StatelessWidget {
  const SmartHouseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Satu-satunya tempat memilih sumber data: Supabase bila kredensial
        // diberikan lewat --dart-define, selain itu data dummy (Mock).
        Provider<SmartHouseService>(
          create: (_) => SupabaseConfig.isConfigured
              ? SupabaseSmartHouseService(Supabase.instance.client)
              : MockSmartHouseService(),
        ),
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(
          create: (ctx) => AuthProvider(ctx.read<SmartHouseService>()),
        ),
        ChangeNotifierProvider(
          create: (ctx) => DashboardProvider(ctx.read<SmartHouseService>()),
        ),
        ChangeNotifierProvider(
          create: (ctx) => ControlProvider(ctx.read<SmartHouseService>()),
        ),
        ChangeNotifierProxyProvider<SettingsProvider, NotificationProvider>(
          create: (ctx) =>
              NotificationProvider(ctx.read<SmartHouseService>()),
          update: (_, settings, notifProvider) =>
              notifProvider!..setAlertsEnabled(settings.alertsEnabled),
        ),
      ],
      child: Consumer2<AuthProvider, SettingsProvider>(
        builder: (context, auth, settings, _) => MaterialApp(
          title: 'Smart House 1',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: settings.themeMode,
          home: auth.isAuthenticated ? const HomeShell() : const LoginScreen(),
        ),
      ),
    );
  }
}

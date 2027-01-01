import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/supabase_config.dart';
import 'services/alert_notifier.dart';
import 'services/local_alert_notifier.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (SupabaseConfig.isConfigured) {
    // Juga memulihkan sesi login yang tersimpan di perangkat.
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.publishableKey,
    );
  }

  final prefs = await SharedPreferences.getInstance();

  // Notifikasi status bar hanya di Android; platform lain cukup di dalam aplikasi.
  final AlertNotifier alertNotifier =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? await LocalAlertNotifier.create()
      : const NoopAlertNotifier();

  runApp(SmartHouseApp(prefs: prefs, alertNotifier: alertNotifier));
}

/// Kredensial Supabase dibaca saat build, bukan ditulis di kode:
///
/// ```bash
/// flutter run --dart-define-from-file=supabase.env.json
/// ```
///
/// Isi `supabase.env.json` (jangan di-commit):
/// ```json
/// { "SUPABASE_URL": "https://xxxx.supabase.co", "SUPABASE_PUBLISHABLE_KEY": "sb_publishable_..." }
/// ```
///
/// Bila kosong, aplikasi otomatis memakai [MockSmartHouseService].
class SupabaseConfig {
  SupabaseConfig._();

  static const url = String.fromEnvironment('SUPABASE_URL');
  static const publishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;
}

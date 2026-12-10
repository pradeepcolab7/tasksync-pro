/// Application-wide client-safe configuration loaded from `--dart-define`.
/// Server-side secrets (service role keys, OAuth secrets, GitHub App keys,
/// AI provider keys) must NEVER be placed in client-side configuration.
class AppConfig {
  AppConfig._();

  static const String appName = 'TaskSync Pro';
  static const String packageId = 'com.tasksyncpro.app';
  static const String tagline = 'Plan Smarter. Work Together. Achieve More.';

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  static const String appEnv = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'development',
  );

  static const String defaultTimezone = String.fromEnvironment(
    'DEFAULT_TIMEZONE',
    defaultValue: 'Asia/Kolkata',
  );

  static const String appUpdateManifestUrl = String.fromEnvironment(
    'APP_UPDATE_MANIFEST_URL',
    defaultValue: '',
  );

  static const bool enableDemoMode = bool.fromEnvironment(
    'ENABLE_DEMO_MODE',
    defaultValue: true,
  );

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty &&
      supabaseAnonKey.isNotEmpty &&
      !supabaseUrl.contains('your-project-ref');
}

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_config.dart';

class SupabaseService {
  SupabaseService._();

  static bool _initialized = false;
  static bool get isInitialized => _initialized;

  static Future<void> initialize() async {
    if (!AppConfig.isSupabaseConfigured) {
      debugPrint(
        '[SupabaseService] SUPABASE_URL/SUPABASE_ANON_KEY not configured. Running in local offline-first mode.',
      );
      return;
    }

    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
    _initialized = true;
  }

  static SupabaseClient? get clientOrNull =>
      _initialized ? Supabase.instance.client : null;

  static String? get currentUserId =>
      _initialized ? Supabase.instance.client.auth.currentUser?.id : null;
}

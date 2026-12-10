import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/database/local_database.dart';
import '../core/services/supabase_service.dart';
import '../core/services/sync_service.dart';
import '../core/theme/app_theme.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final syncServiceProvider = Provider<SyncService>((ref) {
  return SyncService(ref.watch(databaseProvider));
});

final currentUserIdProvider = StateProvider<String>((ref) {
  return SupabaseService.currentUserId ?? 'local-user-default';
});

final userRoleProvider = StateProvider<String>((ref) => 'registered_user');

final activeWorkspaceIdProvider = StateProvider<String>((ref) {
  return 'ws-personal-default';
});

final themeChoiceProvider = StateProvider<AppThemeChoice>((ref) {
  return AppThemeChoice.dark;
});

final accentColorProvider = StateProvider<Color>((ref) {
  return AppTokens.primaryIndigo;
});

final sidebarCollapsedProvider = StateProvider<bool>((ref) => false);

final localeProvider = StateProvider<Locale>((ref) {
  return const Locale('en');
});

final fontScaleProvider = StateProvider<double>((ref) => 1.0);

final dateFormatProvider = StateProvider<String>((ref) => 'dd/MM/yyyy');

final syncSummaryProvider = StateProvider<SyncSummary>((ref) {
  return SyncSummary(
    status: SupabaseService.isInitialized
        ? SyncStateStatus.idle
        : SyncStateStatus.offline,
  );
});

final lastBackupTimestampProvider = StateProvider<DateTime?>((ref) => null);

final globalSearchQueryProvider = StateProvider<String>((ref) => '');

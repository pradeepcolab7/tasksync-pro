import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app/providers.dart';
import 'core/config/app_config.dart';
import 'core/router/app_router.dart';
import 'core/services/notification_service.dart';
import 'core/services/settings_persistence.dart';
import 'core/services/supabase_service.dart';
import 'core/services/sync_service.dart';
import 'core/theme/app_theme.dart';
import 'shared/widgets/creator_credit.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const ProviderScope(
      child: TaskSyncProApp(),
    ),
  );
}

class TaskSyncProApp extends ConsumerStatefulWidget {
  const TaskSyncProApp({super.key, this.skipBootstrap = false});
  final bool skipBootstrap;

  @override
  ConsumerState<TaskSyncProApp> createState() => _TaskSyncProAppState();
}

class _TaskSyncProAppState extends ConsumerState<TaskSyncProApp> {
  @override
  void initState() {
    super.initState();
    if (!widget.skipBootstrap) {
      Future.microtask(_bootstrapServices);
    }
  }

  Future<void> _bootstrapServices() async {
    try {
      await NotificationService.initialize()
          .timeout(const Duration(seconds: 4));
    } catch (e) {
      debugPrint('[NotificationService] Init skipped: $e');
    }

    try {
      await SupabaseService.initialize().timeout(const Duration(seconds: 6));
      if (!mounted) return;
      final uid = SupabaseService.currentUserId;
      if (uid != null) {
        ref.read(currentUserIdProvider.notifier).state = uid;
        ref.read(syncSummaryProvider.notifier).state = const SyncSummary(
          status: SyncStateStatus.idle,
        );
        final role = await SupabaseService.fetchUserRole(uid)
            .timeout(const Duration(seconds: 4));
        if (mounted) {
          ref.read(userRoleProvider.notifier).state = role;
          appRouter.go('/dashboard');
        }
      } else if (SupabaseService.isInitialized) {
        ref.read(syncSummaryProvider.notifier).state = const SyncSummary(
          status: SyncStateStatus.idle,
        );
      }
    } catch (e) {
      debugPrint('[SupabaseService] Init skipped: $e');
    }

    try {
      final savedTheme = await SettingsPersistence.loadThemeChoice()
          .timeout(const Duration(seconds: 2));
      final savedAccent = await SettingsPersistence.loadAccentColor()
          .timeout(const Duration(seconds: 2));
      final savedFontScale = await SettingsPersistence.loadFontScale()
          .timeout(const Duration(seconds: 2));
      final savedLocale = await SettingsPersistence.loadLocale()
          .timeout(const Duration(seconds: 2));
      if (!mounted) return;
      if (savedTheme != null) {
        ref.read(themeChoiceProvider.notifier).state = savedTheme;
      }
      if (savedAccent != null) {
        ref.read(accentColorProvider.notifier).state = savedAccent;
      }
      if (savedFontScale != null) {
        ref.read(fontScaleProvider.notifier).state = savedFontScale;
      }
      if (savedLocale != null) {
        ref.read(localeProvider.notifier).state = savedLocale;
      }
    } catch (e) {
      debugPrint('[SettingsPersistence] Load skipped: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeChoice = ref.watch(themeChoiceProvider);
    final accentColor = ref.watch(accentColorProvider);
    final locale = ref.watch(localeProvider);
    final fontScale = ref.watch(fontScaleProvider);

    final themeMode = switch (themeChoice) {
      AppThemeChoice.light => ThemeMode.light,
      AppThemeChoice.dark || AppThemeChoice.amoled => ThemeMode.dark,
      AppThemeChoice.system => ThemeMode.system,
    };

    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      routerConfig: appRouter,
      locale: locale,
      supportedLocales: const [
        Locale('en'),
        Locale('hi'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: themeMode,
      theme: AppTheme.buildLightTheme(accentColor: accentColor),
      darkTheme: AppTheme.buildDarkTheme(
        accentColor: accentColor,
        amoled: themeChoice == AppThemeChoice.amoled,
      ),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(fontScale)),
          child: Stack(
            children: [
              child ?? const SizedBox.shrink(),
              Positioned(
                right: 10,
                bottom: mq.size.width < 840 ? 88 : 10,
                child: const CreatorCredit(),
              ),
            ],
          ),
        );
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app/providers.dart';
import 'core/config/app_config.dart';
import 'core/router/app_router.dart';
import 'core/services/notification_service.dart';
import 'core/services/settings_persistence.dart';
import 'core/services/supabase_service.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await NotificationService.initialize();
  } catch (e) {
    debugPrint('[NotificationService] Init skipped: $e');
  }
  try {
    await SupabaseService.initialize();
  } catch (e) {
    debugPrint('[SupabaseService] Init skipped: $e');
  }

  final savedTheme = await SettingsPersistence.loadThemeChoice();
  final savedAccent = await SettingsPersistence.loadAccentColor();
  final savedFontScale = await SettingsPersistence.loadFontScale();
  final savedLocale = await SettingsPersistence.loadLocale();
  final activeUid = SupabaseService.currentUserId;
  String activeRole = 'registered_user';
  if (activeUid != null) {
    try {
      activeRole = await SupabaseService.fetchUserRole(activeUid);
    } catch (_) {}
  }

  runApp(
    ProviderScope(
      overrides: [
        userRoleProvider.overrideWith((_) => activeRole),
        if (savedTheme != null) themeChoiceProvider.overrideWith((_) => savedTheme),
        if (savedAccent != null)
          accentColorProvider.overrideWith((_) => savedAccent),
        if (savedFontScale != null)
          fontScaleProvider.overrideWith((_) => savedFontScale),
        if (savedLocale != null) localeProvider.overrideWith((_) => savedLocale),
      ],
      child: const TaskSyncProApp(),
    ),
  );
}

class TaskSyncProApp extends ConsumerWidget {
  const TaskSyncProApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}

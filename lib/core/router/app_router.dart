import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/supabase_service.dart';
import '../../features/academics/presentation/academics_screen.dart';
import '../../features/admin/presentation/admin_screen.dart';
import '../../features/ai_assistant/presentation/ai_assistant_screen.dart';
import '../../features/analytics/presentation/analytics_screen.dart';
import '../../features/authentication/presentation/auth_screen.dart';
import '../../features/authentication/presentation/forgot_password_screen.dart';
import '../../features/authentication/presentation/verify_email_screen.dart';
import '../../features/backup/presentation/backup_screen.dart';
import '../../features/calendar/presentation/calendar_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/focus/presentation/focus_timer_screen.dart';
import '../../features/goals/presentation/goals_screen.dart';
import '../../features/habits/presentation/habits_screen.dart';
import '../../features/landing/presentation/landing_screen.dart';
import '../../features/notes/presentation/notes_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/projects/presentation/projects_screen.dart';
import '../../features/research/presentation/research_screen.dart';
import '../../features/settings/presentation/more_menu_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/tasks/presentation/tasks_screen.dart';
import '../../features/workspaces/presentation/workspaces_screen.dart';
import '../../shared/widgets/app_shell.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _shellNavigatorKey =
    GlobalKey<NavigatorState>();

const _publicRoutes = {'/', '/landing', '/auth', '/verify-email', '/forgot-password'};

final appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/landing',
  redirect: (context, state) {
    final path = state.matchedLocation;
    // Enforce auth guard when Supabase is configured; allow offline-only tests
    // when Supabase is not initialized.
    if (SupabaseService.isInitialized) {
      final user = SupabaseService.clientOrNull?.auth.currentUser;
      final isPublic = _publicRoutes.contains(path);
      if (user == null && !isPublic) {
        return '/landing';
      }
      if (user != null && (path == '/landing' || path == '/')) {
        return '/dashboard';
      }
    } else if (path == '/') {
      return '/landing';
    }
    return null;
  },
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const LandingScreen(),
    ),
    GoRoute(
      path: '/landing',
      builder: (context, state) => const LandingScreen(),
    ),
    GoRoute(
      path: '/auth',
      builder: (context, state) => AuthScreen(
        initialRegisterMode: state.uri.queryParameters['mode'] == 'register',
      ),
    ),
    GoRoute(
      path: '/verify-email',
      builder: (context, state) => VerifyEmailScreen(
        initialEmail: state.uri.queryParameters['email'] ?? '',
        isOtpLogin: state.uri.queryParameters['otpLogin'] == 'true',
      ),
    ),
    GoRoute(
      path: '/forgot-password',
      builder: (context, state) => const ForgotPasswordScreen(),
    ),
    ShellRoute(
      navigatorKey: _shellNavigatorKey,
      builder: (context, state, child) => AppShell(child: child),
      routes: [
        GoRoute(
          path: '/dashboard',
          builder: (context, state) => const DashboardScreen(),
        ),
        GoRoute(
          path: '/tasks',
          builder: (context, state) => const TasksScreen(),
        ),
        GoRoute(
          path: '/calendar',
          builder: (context, state) => const CalendarScreen(),
        ),
        GoRoute(
          path: '/projects',
          builder: (context, state) => const ProjectsScreen(),
        ),
        GoRoute(
          path: '/more',
          builder: (context, state) => const MoreMenuScreen(),
        ),
        GoRoute(
          path: '/workspaces',
          builder: (context, state) => const WorkspacesScreen(),
        ),
        GoRoute(
          path: '/research',
          builder: (context, state) => const ResearchScreen(),
        ),
        GoRoute(
          path: '/academics',
          builder: (context, state) => const AcademicsScreen(),
        ),
        GoRoute(
          path: '/notes',
          builder: (context, state) => const NotesScreen(),
        ),
        GoRoute(
          path: '/habits',
          builder: (context, state) => const HabitsScreen(),
        ),
        GoRoute(
          path: '/goals',
          builder: (context, state) => const GoalsScreen(),
        ),
        GoRoute(
          path: '/focus',
          builder: (context, state) => const FocusTimerScreen(),
        ),
        GoRoute(
          path: '/analytics',
          builder: (context, state) => const AnalyticsScreen(),
        ),
        GoRoute(
          path: '/ai',
          builder: (context, state) => const AiAssistantScreen(),
        ),
        GoRoute(
          path: '/notifications',
          builder: (context, state) => const NotificationsScreen(),
        ),
        GoRoute(
          path: '/backup',
          builder: (context, state) => const BackupScreen(),
        ),
        GoRoute(
          path: '/settings',
          builder: (context, state) => const SettingsScreen(),
        ),
        GoRoute(
          path: '/admin',
          builder: (context, state) => const AdminScreen(),
        ),
      ],
    ),
  ],
);

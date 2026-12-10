import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/providers.dart';

class MoreMenuScreen extends ConsumerWidget {
  const MoreMenuScreen({super.key});

  static const _items = [
    (
      route: '/workspaces',
      title: 'Shared Workspaces',
      sub: 'Friends, family, academic teams & roles',
      icon: Icons.groups_outlined
    ),
    (
      route: '/research',
      title: 'Research Tracker',
      sub: 'Manuscripts, experiments, datasets, grants',
      icon: Icons.science_outlined
    ),
    (
      route: '/academics',
      title: 'Academic Planner',
      sub: 'Sessions, subjects, lectures, student projects',
      icon: Icons.school_outlined
    ),
    (
      route: '/notes',
      title: 'Notes & Documents',
      sub: 'Markdown, checklists, attachments',
      icon: Icons.note_alt_outlined
    ),
    (
      route: '/habits',
      title: 'Habit Tracker',
      sub: 'Daily/weekly habits, streaks & heatmaps',
      icon: Icons.local_fire_department_outlined
    ),
    (
      route: '/goals',
      title: 'Goals',
      sub: 'Short-term, quarterly & annual milestones',
      icon: Icons.flag_outlined
    ),
    (
      route: '/focus',
      title: 'Focus Timer',
      sub: 'Pomodoro 25/5/15 linked to tasks',
      icon: Icons.timer_outlined
    ),
    (
      route: '/analytics',
      title: 'Analytics',
      sub: 'Task trends, workload & productivity charts',
      icon: Icons.bar_chart_outlined
    ),
    (
      route: '/ai',
      title: 'AI Assistant & Voice',
      sub: 'Smart task creation & English/Hindi voice',
      icon: Icons.auto_awesome_outlined
    ),
    (
      route: '/notifications',
      title: 'Notifications',
      sub: 'Reminders, briefings & diagnostics',
      icon: Icons.notifications_active_outlined
    ),
    (
      route: '/backup',
      title: 'Backup & Restore',
      sub: 'AES-256-GCM encrypted private GitHub backups',
      icon: Icons.backup_outlined
    ),
    (
      route: '/settings',
      title: 'Settings',
      sub: 'Themes, language, security & APK updates',
      icon: Icons.settings_outlined
    ),
    (
      route: '/auth',
      title: 'Profile & Account',
      sub: 'Multi-user login, export & account deletion',
      icon: Icons.person_outline
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(userRoleProvider);
    final isAdmin = role == 'super_admin' || role == 'admin';
    final items = [
      if (isAdmin)
        (
          route: '/admin',
          title: 'Administrator Control Panel',
          sub: 'Platform stats, user management & audit logs',
          icon: Icons.admin_panel_settings_outlined,
        ),
      ..._items,
    ];
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 6),
      itemBuilder: (ctx, i) {
        final item = items[i];
        return Card(
          child: ListTile(
            leading: Icon(item.icon, color: const Color(0xFF0D9488)),
            title: Text(item.title,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(item.sub),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go(item.route),
          ),
        );
      },
    );
  }
}

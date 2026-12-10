import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../core/database/local_database.dart';
import '../../core/services/settings_persistence.dart';
import '../../core/theme/app_theme.dart';
import '../../features/tasks/presentation/quick_add_sheet.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child});
  final Widget child;

  static const _destinations = [
    (
      route: '/dashboard',
      label: 'Dashboard',
      icon: Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded
    ),
    (
      route: '/tasks',
      label: 'Tasks',
      icon: Icons.check_circle_outline,
      activeIcon: Icons.check_circle
    ),
    (
      route: '/calendar',
      label: 'Calendar',
      icon: Icons.calendar_month_outlined,
      activeIcon: Icons.calendar_month
    ),
    (
      route: '/projects',
      label: 'Projects',
      icon: Icons.folder_outlined,
      activeIcon: Icons.folder
    ),
    (
      route: '/analytics',
      label: 'Analytics',
      icon: Icons.pie_chart_outline,
      activeIcon: Icons.pie_chart
    ),
    (
      route: '/more',
      label: 'More',
      icon: Icons.apps_outlined,
      activeIcon: Icons.apps
    ),
  ];

  int _selectedIndex(String location) {
    for (var i = 0; i < _destinations.length; i++) {
      if (location.startsWith(_destinations[i].route)) return i;
    }
    return 5; // More sub-routes highlight More
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = GoRouterState.of(context).matchedLocation;
    final selectedIdx = _selectedIndex(location);
    final isProjectsRoute = location.startsWith('/projects');
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 840;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final collapsed = ref.watch(sidebarCollapsedProvider);
    final syncSummary = ref.watch(syncSummaryProvider);
    final locale = ref.watch(localeProvider);
    final db = ref.watch(databaseProvider);
    final userId = ref.watch(currentUserIdProvider);

    return StreamBuilder<List<LocalTask>>(
      stream: (db.select(db.localTasks)
            ..where((t) =>
                t.userId.equals(userId) &
                t.isDeleted.equals(false) &
                t.status.isNotValue('completed')))
          .watch(),
      builder: (context, taskSnap) {
        final pendingCount = taskSnap.data?.length ?? 0;

        return Scaffold(
          body: Row(
            children: [
              if (isWide)
                _SidebarNav(
                  destinations: _destinations,
                  selectedIdx: selectedIdx,
                  collapsed: collapsed || width < 1180,
                  pendingCount: pendingCount,
                  isDark: isDark,
                  onSelect: (idx) => context.go(_destinations[idx].route),
                  onToggleCollapse: () => ref
                      .read(sidebarCollapsedProvider.notifier)
                      .state = !collapsed,
                  onQuickAdd: () => showQuickAddTaskSheet(context),
                  onAccount: () => context.go('/auth'),
                ),
              Expanded(
                child: Column(
                  children: [
                    _TopHeaderBar(
                      isDark: isDark,
                      isWide: isWide,
                      showQuickAdd: !isProjectsRoute,
                      syncSummaryStatus: syncSummary.status.name.toUpperCase(),
                      isSynced: syncSummary.status.name == 'synced',
                      langCode: locale.languageCode.toUpperCase(),
                      onSearchTap: () => _showGlobalSearchDialog(context, ref),
                      onVoiceTap: () => context.go('/ai'),
                      onQuickAdd: () => showQuickAddTaskSheet(context),
                      onNotificationsTap: () => context.go('/notifications'),
                      onSyncTap: () async {
                        final res = await ref
                            .read(syncServiceProvider)
                            .processOutbox(userId);
                        ref.read(syncSummaryProvider.notifier).state = res;
                      },
                      onLangToggle: () async {
                        final next = locale.languageCode == 'en'
                            ? const Locale('hi')
                            : const Locale('en');
                        ref.read(localeProvider.notifier).state = next;
                        await SettingsPersistence.saveLocale(next);
                      },
                      onProfileTap: () => context.go('/auth'),
                    ),
                    Expanded(child: child),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: isWide
              ? null
              : NavigationBar(
                  selectedIndex: selectedIdx > 4 ? 4 : selectedIdx,
                  onDestinationSelected: (idx) {
                    if (idx == 4) {
                      context.go('/more');
                    } else {
                      context.go(_destinations[idx].route);
                    }
                  },
                  destinations: [
                    for (var i = 0; i < 4; i++)
                      NavigationDestination(
                        icon: i == 1 && pendingCount > 0
                            ? Badge.count(
                                count: pendingCount,
                                child: Icon(_destinations[i].icon),
                              )
                            : Icon(_destinations[i].icon),
                        selectedIcon: Icon(_destinations[i].activeIcon),
                        label: _destinations[i].label,
                      ),
                    const NavigationDestination(
                      icon: Icon(Icons.apps_outlined),
                      selectedIcon: Icon(Icons.apps),
                      label: 'More',
                    ),
                  ],
                ),
          floatingActionButton: isWide || isProjectsRoute
              ? null
              : FloatingActionButton(
                  heroTag: 'mobile_quick_add',
                  tooltip: 'Quick Add Task',
                  onPressed: () => showQuickAddTaskSheet(context),
                  child: const Icon(Icons.add),
                ),
        );
      },
    );
  }

  Future<void> _showGlobalSearchDialog(
      BuildContext context, WidgetRef ref) async {
    final controller =
        TextEditingController(text: ref.read(globalSearchQueryProvider));
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Global Search'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Search tasks, notes, manuscripts, projects...',
            prefixIcon: Icon(Icons.search),
          ),
          onSubmitted: (val) {
            ref.read(globalSearchQueryProvider.notifier).state = val.trim();
            Navigator.of(ctx).pop();
            context.go('/tasks');
          },
        ),
        actions: [
          TextButton(
            onPressed: () {
              ref.read(globalSearchQueryProvider.notifier).state = '';
              Navigator.of(ctx).pop();
            },
            child: const Text('Clear'),
          ),
          FilledButton(
            onPressed: () {
              ref.read(globalSearchQueryProvider.notifier).state =
                  controller.text.trim();
              Navigator.of(ctx).pop();
              context.go('/tasks');
            },
            child: const Text('Search'),
          ),
        ],
      ),
    );
  }
}

class _SidebarNav extends StatelessWidget {
  const _SidebarNav({
    required this.destinations,
    required this.selectedIdx,
    required this.collapsed,
    required this.pendingCount,
    required this.isDark,
    required this.onSelect,
    required this.onToggleCollapse,
    required this.onQuickAdd,
    required this.onAccount,
  });

  final List<({String route, String label, IconData icon, IconData activeIcon})>
      destinations;
  final int selectedIdx;
  final bool collapsed;
  final int pendingCount;
  final bool isDark;
  final ValueChanged<int> onSelect;
  final VoidCallback onToggleCollapse;
  final VoidCallback onQuickAdd;
  final VoidCallback onAccount;

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF0D1221) : Colors.white;
    final border = isDark ? AppTokens.darkBorder : AppTokens.lightBorder;
    final w = collapsed ? 76.0 : 210.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: w,
      decoration: BoxDecoration(
        color: bg,
        border: Border(right: BorderSide(color: border)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 16),
          InkWell(
            onTap: onToggleCollapse,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                mainAxisAlignment: collapsed
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppTokens.primaryIndigo, AppTokens.darkAccent],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.bolt_rounded,
                        color: Colors.white, size: 22),
                  ),
                  if (!collapsed) ...[
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'TaskSync Pro',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: destinations.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (_, i) {
                final d = destinations[i];
                final selected = i == selectedIdx;
                final activeColor =
                    isDark ? AppTokens.darkAccent : AppTokens.primaryIndigo;
                return Tooltip(
                  message: d.label,
                  child: InkWell(
                    onTap: () => onSelect(i),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      height: 44,
                      padding:
                          EdgeInsets.symmetric(horizontal: collapsed ? 0 : 12),
                      decoration: BoxDecoration(
                        color: selected
                            ? (isDark
                                ? Colors.white.withValues(alpha: 0.12)
                                : activeColor.withValues(alpha: 0.12))
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: selected
                            ? Border.all(
                                color: activeColor.withValues(alpha: 0.35))
                            : null,
                      ),
                      child: Row(
                        mainAxisAlignment: collapsed
                            ? MainAxisAlignment.center
                            : MainAxisAlignment.start,
                        children: [
                          Icon(
                            selected ? d.activeIcon : d.icon,
                            size: 20,
                            color: selected
                                ? (isDark ? Colors.white : activeColor)
                                : (isDark
                                    ? AppTokens.darkTextSecondary
                                    : AppTokens.lightTextSecondary),
                          ),
                          if (!collapsed) ...[
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                d.label,
                                style: TextStyle(
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  fontSize: 13.5,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (i == 1 && pendingCount > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: activeColor.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '$pendingCount',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: activeColor,
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: IconButton(
              tooltip: 'Profile & Account',
              onPressed: onAccount,
              icon: const Icon(Icons.logout_rounded, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopHeaderBar extends StatelessWidget {
  const _TopHeaderBar({
    required this.isDark,
    required this.isWide,
    required this.showQuickAdd,
    required this.syncSummaryStatus,
    required this.isSynced,
    required this.langCode,
    required this.onSearchTap,
    required this.onVoiceTap,
    required this.onQuickAdd,
    required this.onNotificationsTap,
    required this.onSyncTap,
    required this.onLangToggle,
    required this.onProfileTap,
  });

  final bool isDark;
  final bool isWide;
  final bool showQuickAdd;
  final String syncSummaryStatus;
  final bool isSynced;
  final String langCode;
  final VoidCallback onSearchTap;
  final VoidCallback onVoiceTap;
  final VoidCallback onQuickAdd;
  final VoidCallback onNotificationsTap;
  final VoidCallback onSyncTap;
  final VoidCallback onLangToggle;
  final VoidCallback onProfileTap;

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? AppTokens.darkBackground : AppTokens.lightCard;
    final surface = isDark ? AppTokens.darkSurface : AppTokens.lightBackground;
    final border = isDark ? AppTokens.darkBorder : AppTokens.lightBorder;

    return Container(
      height: 62,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: bg,
        border: Border(bottom: BorderSide(color: border)),
      ),
      child: Row(
        children: [
          if (!isWide) ...[
            const Icon(Icons.bolt_rounded, color: AppTokens.darkAccent),
            const SizedBox(width: 6),
            const Text(
              'TaskSync Pro',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            flex: 3,
            child: InkWell(
              onTap: onSearchTap,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search,
                        size: 18,
                        color: isDark
                            ? AppTokens.darkTextSecondary
                            : AppTokens.lightTextSecondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Search tasks, notes, projects...',
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark
                              ? AppTokens.darkTextSecondary
                              : AppTokens.lightTextSecondary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isWide)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTokens.primaryIndigo.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          '⌘K',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF818CF8),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'AI & Voice Quick Capture',
            icon: const Icon(Icons.mic_none_rounded, size: 20),
            onPressed: onVoiceTap,
          ),
          if (isWide && showQuickAdd) ...[
            const SizedBox(width: 4),
            OutlinedButton.icon(
              onPressed: onQuickAdd,
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: border),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('New Task', style: TextStyle(fontSize: 12.5)),
            ),
            const SizedBox(width: 8),
            ActionChip(
              avatar: Icon(
                isSynced ? Icons.cloud_done : Icons.cloud_queue,
                size: 15,
                color: AppTokens.darkAccent,
              ),
              label: Text(
                syncSummaryStatus,
                style:
                    const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              ),
              backgroundColor:
                  AppTokens.darkAccent.withValues(alpha: isDark ? 0.12 : 0.08),
              side: BorderSide(
                  color: AppTokens.darkAccent.withValues(alpha: 0.35)),
              onPressed: onSyncTap,
            ),
          ],
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_outlined, size: 20),
            onPressed: onNotificationsTap,
          ),
          IconButton(
            tooltip: 'Profile & Account',
            icon: const CircleAvatar(
              radius: 14,
              backgroundColor: AppTokens.primaryIndigo,
              child: Icon(Icons.person, size: 16, color: Colors.white),
            ),
            onPressed: onProfileTap,
          ),
          if (isWide)
            TextButton.icon(
              onPressed: onLangToggle,
              icon: const Icon(Icons.language, size: 16),
              label: Text(langCode == 'EN' ? 'ENG' : 'हिं',
                  style: const TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }
}

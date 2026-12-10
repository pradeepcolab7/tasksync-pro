import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../features/tasks/presentation/quick_add_sheet.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child});
  final Widget child;

  static const _destinations = [
    (
      route: '/dashboard',
      label: 'Dashboard',
      icon: Icons.dashboard_outlined,
      activeIcon: Icons.dashboard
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
      icon: Icons.view_kanban_outlined,
      activeIcon: Icons.view_kanban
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
    return 4; // More sub-routes highlight More
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = GoRouterState.of(context).matchedLocation;
    final selectedIdx = _selectedIndex(location);
    final isWide = MediaQuery.sizeOf(context).width >= 840;
    final syncSummary = ref.watch(syncSummaryProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset(
              'assets/branding/favicon.png',
              width: 28,
              height: 28,
              errorBuilder: (_, __, ___) =>
                  const Icon(Icons.task_alt, color: Color(0xFF0D9488)),
            ),
            const SizedBox(width: 10),
            const Text(
              'TaskSync Pro',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Global Search',
            icon: const Icon(Icons.search),
            onPressed: () => _showGlobalSearchDialog(context, ref),
          ),
          IconButton(
            tooltip: 'AI & Voice Quick Capture',
            icon: const Icon(Icons.auto_awesome),
            onPressed: () => context.go('/ai'),
          ),
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.go('/notifications'),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ActionChip(
              avatar: Icon(
                syncSummary.status.name == 'synced'
                    ? Icons.cloud_done
                    : Icons.cloud_off,
                size: 16,
              ),
              label: Text(
                syncSummary.status.name.toUpperCase(),
                style:
                    const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              ),
              onPressed: () async {
                final userId = ref.read(currentUserIdProvider);
                final res =
                    await ref.read(syncServiceProvider).processOutbox(userId);
                ref.read(syncSummaryProvider.notifier).state = res;
              },
            ),
          ),
        ],
      ),
      body: Row(
        children: [
          if (isWide)
            NavigationRail(
              selectedIndex: selectedIdx,
              extended: MediaQuery.sizeOf(context).width >= 1120,
              onDestinationSelected: (idx) =>
                  context.go(_destinations[idx].route),
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: FloatingActionButton.extended(
                  heroTag: 'rail_quick_add',
                  onPressed: () => showQuickAddTaskSheet(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Quick Add'),
                ),
              ),
              destinations: _destinations
                  .map(
                    (d) => NavigationRailDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.activeIcon),
                      label: Text(d.label),
                    ),
                  )
                  .toList(),
            ),
          Expanded(child: child),
        ],
      ),
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: selectedIdx,
              onDestinationSelected: (idx) =>
                  context.go(_destinations[idx].route),
              destinations: _destinations
                  .map(
                    (d) => NavigationDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.activeIcon),
                      label: d.label,
                    ),
                  )
                  .toList(),
            ),
      floatingActionButton: isWide
          ? null
          : FloatingActionButton(
              heroTag: 'mobile_quick_add',
              tooltip: 'Quick Add Task',
              onPressed: () => showQuickAddTaskSheet(context),
              child: const Icon(Icons.add),
            ),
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

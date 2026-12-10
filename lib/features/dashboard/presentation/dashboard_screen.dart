import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/providers.dart';
import '../../../core/database/local_database.dart';
import '../../../core/services/demo_data_service.dart';
import '../../tasks/presentation/quick_add_sheet.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  final Set<String> _hiddenWidgets = {};

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final userId = ref.watch(currentUserIdProvider);
    final wsId = ref.watch(activeWorkspaceIdProvider);
    final syncSummary = ref.watch(syncSummaryProvider);
    final lastBackup = ref.watch(lastBackupTimestampProvider);

    return StreamBuilder<List<LocalTask>>(
      stream: (db.select(db.localTasks)
            ..where((t) =>
                t.userId.equals(userId) &
                t.isDeleted.equals(false) &
                t.isArchived.equals(false)))
          .watch(),
      builder: (context, taskSnap) {
        final tasks = taskSnap.data ?? const <LocalTask>[];
        final now = DateTime.now();
        final todayStart = DateTime(now.year, now.month, now.day);
        final todayEnd = todayStart.add(const Duration(days: 1));

        final todayTasks = tasks
            .where((t) =>
                t.status != 'completed' &&
                t.dueAt != null &&
                !t.dueAt!.toLocal().isBefore(todayStart) &&
                t.dueAt!.toLocal().isBefore(todayEnd))
            .toList();
        final overdueTasks = tasks
            .where((t) =>
                t.status != 'completed' &&
                t.dueAt != null &&
                t.dueAt!.toLocal().isBefore(todayStart))
            .toList();
        final upcomingTasks = tasks
            .where((t) =>
                t.status != 'completed' &&
                t.dueAt != null &&
                !t.dueAt!.toLocal().isBefore(todayEnd))
            .toList();
        final completedTasks =
            tasks.where((t) => t.status == 'completed').toList();
        final highPriorityTasks = tasks
            .where((t) =>
                t.status != 'completed' &&
                ['critical', 'urgent', 'high'].contains(t.priority))
            .toList();

        return RefreshIndicator(
          onRefresh: () async {
            final res =
                await ref.read(syncServiceProvider).processOutbox(userId);
            ref.read(syncSummaryProvider.notifier).state = res;
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Smart Dashboard',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Plan Smarter. Work Together. Achieve More.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (tasks.isEmpty)
                    OutlinedButton.icon(
                      onPressed: () => DemoDataService.seedDemoData(
                        db: db,
                        userId: userId,
                        workspaceId: wsId,
                      ),
                      icon: const Icon(Icons.auto_awesome),
                      label: const Text('Load Demo Data'),
                    ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Customize Dashboard Widgets',
                    icon: const Icon(Icons.tune),
                    onPressed: () => _showCustomizeDialog(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Quick Actions Row
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _QuickActionChip(
                      icon: Icons.add_task,
                      label: 'New Task',
                      onTap: () => showQuickAddTaskSheet(context),
                    ),
                    _QuickActionChip(
                      icon: Icons.note_add,
                      label: 'New Note',
                      onTap: () => context.go('/notes'),
                    ),
                    _QuickActionChip(
                      icon: Icons.event_available,
                      label: 'Event',
                      onTap: () => context.go('/calendar'),
                    ),
                    _QuickActionChip(
                      icon: Icons.article,
                      label: 'Manuscript',
                      onTap: () => context.go('/research'),
                    ),
                    _QuickActionChip(
                      icon: Icons.timer,
                      label: 'Focus',
                      onTap: () => context.go('/focus'),
                    ),
                    _QuickActionChip(
                      icon: Icons.flag,
                      label: 'Goal',
                      onTap: () => context.go('/goals'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Summary KPI Grid
              if (!_hiddenWidgets.contains('kpis'))
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _KpiCard(
                      title: "Today's Tasks",
                      value: '${todayTasks.length}',
                      color: const Color(0xFF0D9488),
                      icon: Icons.today,
                      onTap: () => context.go('/tasks'),
                    ),
                    _KpiCard(
                      title: 'Overdue',
                      value: '${overdueTasks.length}',
                      color: Colors.redAccent,
                      icon: Icons.warning_amber_rounded,
                      onTap: () => context.go('/tasks'),
                    ),
                    _KpiCard(
                      title: 'Upcoming',
                      value: '${upcomingTasks.length}',
                      color: const Color(0xFF0F4C81),
                      icon: Icons.upcoming,
                      onTap: () => context.go('/tasks'),
                    ),
                    _KpiCard(
                      title: 'Completed',
                      value: '${completedTasks.length}',
                      color: Colors.green,
                      icon: Icons.check_circle,
                      onTap: () => context.go('/tasks'),
                    ),
                    _KpiCard(
                      title: 'High Priority',
                      value: '${highPriorityTasks.length}',
                      color: Colors.deepOrange,
                      icon: Icons.priority_high,
                      onTap: () => context.go('/tasks'),
                    ),
                  ],
                ),

              const SizedBox(height: 16),

              // Sync & Backup Status Card
              if (!_hiddenWidgets.contains('sync_backup'))
                Card(
                  child: ListTile(
                    leading:
                        const Icon(Icons.cloud_sync, color: Color(0xFF0D9488)),
                    title: Text(
                      'Sync: ${syncSummary.status.name.toUpperCase()} (${syncSummary.pendingOps} pending)',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      lastBackup == null
                          ? 'Last GitHub Backup: Not run yet (configure in Backup & Restore)'
                          : 'Last GitHub Backup: ${lastBackup.toLocal().toString().substring(0, 16)}',
                    ),
                    trailing: TextButton(
                      onPressed: () => context.go('/backup'),
                      child: const Text('Backup'),
                    ),
                  ),
                ),

              const SizedBox(height: 12),

              // Manuscripts & Focus & Habits Live Summaries
              if (!_hiddenWidgets.contains('research_academics'))
                StreamBuilder<List<LocalManuscript>>(
                  stream: (db.select(db.localManuscripts)
                        ..where((m) => m.userId.equals(userId)))
                      .watch(),
                  builder: (context, msSnap) {
                    final manuscripts = msSnap.data ?? const [];
                    return Card(
                      child: ListTile(
                        leading:
                            const Icon(Icons.science, color: Color(0xFF0F4C81)),
                        title: Text(
                          'Research Manuscripts (${manuscripts.length})',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          manuscripts.isEmpty
                              ? 'Track papers, revisions, datasets & experiments'
                              : manuscripts.first.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: TextButton(
                          onPressed: () => context.go('/research'),
                          child: const Text('Open'),
                        ),
                      ),
                    );
                  },
                ),

              const SizedBox(height: 12),

              if (!_hiddenWidgets.contains('habits_focus'))
                StreamBuilder<List<LocalHabit>>(
                  stream: (db.select(db.localHabits)
                        ..where((h) =>
                            h.userId.equals(userId) &
                            h.isDeleted.equals(false)))
                      .watch(),
                  builder: (context, hSnap) {
                    final habits = hSnap.data ?? const [];
                    final todayKey =
                        DateTime.now().toIso8601String().substring(0, 10);
                    final doneToday = habits
                        .where((h) => h.completedDatesJson.contains(todayKey))
                        .length;
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.local_fire_department,
                            color: Colors.orange),
                        title: Text(
                          'Habits Today: $doneToday / ${habits.length}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle:
                            const Text('Maintain daily streaks & heatmaps'),
                        trailing: TextButton(
                          onPressed: () => context.go('/habits'),
                          child: const Text('Track'),
                        ),
                      ),
                    );
                  },
                ),

              const SizedBox(height: 16),

              // Priority Tasks Preview
              if (!_hiddenWidgets.contains('priority_list')) ...[
                Text(
                  'Priority Focus',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                if (highPriorityTasks.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('No high-priority pending tasks. Great job!'),
                    ),
                  )
                else
                  ...highPriorityTasks.take(5).map(
                        (t) => Card(
                          child: ListTile(
                            leading: Icon(
                              Icons.flag,
                              color: t.priority == 'critical'
                                  ? Colors.red
                                  : Colors.deepOrange,
                            ),
                            title: Text(t.title),
                            subtitle: Text(
                              '${t.categoryName} • ${t.priority.toUpperCase()}',
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.check_circle_outline),
                              onPressed: () async {
                                await (db.update(db.localTasks)
                                      ..where((row) => row.id.equals(t.id)))
                                    .write(LocalTasksCompanion(
                                  status: const Value('completed'),
                                  progressPct: const Value(100),
                                  completedAt: Value(DateTime.now().toUtc()),
                                ));
                              },
                            ),
                          ),
                        ),
                      ),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _showCustomizeDialog(BuildContext context) async {
    final options = {
      'kpis': 'Task KPI Summary',
      'sync_backup': 'Sync & GitHub Backup Status',
      'research_academics': 'Research Manuscripts',
      'habits_focus': 'Habits & Streaks',
      'priority_list': 'Priority Focus List',
    };
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Customize Dashboard Widgets'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: options.entries
                .map(
                  (e) => CheckboxListTile(
                    title: Text(e.value),
                    value: !_hiddenWidgets.contains(e.key),
                    onChanged: (visible) {
                      setDialogState(() {
                        if (visible == true) {
                          _hiddenWidgets.remove(e.key);
                        } else {
                          _hiddenWidgets.add(e.key);
                        }
                      });
                      setState(() {});
                    },
                  ),
                )
                .toList(),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionChip extends StatelessWidget {
  const _QuickActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        avatar: Icon(icon, size: 18),
        label: Text(label),
        onPressed: onTap,
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.title,
    required this.value,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String value;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 165,
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(height: 8),
                Text(
                  value,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(title, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

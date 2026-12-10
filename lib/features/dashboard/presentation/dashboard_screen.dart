import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/providers.dart';
import '../../../core/database/local_database.dart';
import '../../../core/services/demo_data_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../tasks/presentation/quick_add_sheet.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  final Set<String> _hiddenWidgets = {};
  String _tableFilter = 'All time'; // All time | Monthly | Weekly

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final userId = ref.watch(currentUserIdProvider);
    final wsId = ref.watch(activeWorkspaceIdProvider);
    final syncSummary = ref.watch(syncSummaryProvider);
    final lastBackup = ref.watch(lastBackupTimestampProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return StreamBuilder<List<LocalTask>>(
      stream: (db.select(db.localTasks)
            ..where((t) =>
                t.userId.equals(userId) &
                t.isDeleted.equals(false) &
                t.isArchived.equals(false))
            ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
          .watch(),
      builder: (context, taskSnap) {
        final tasks = taskSnap.data ?? const <LocalTask>[];
        final now = DateTime.now();
        final todayStart = DateTime(now.year, now.month, now.day);
        final todayEnd = todayStart.add(const Duration(days: 1));
        final weekStart = todayStart.subtract(const Duration(days: 7));
        final monthStart = todayStart.subtract(const Duration(days: 30));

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

        final todaySpotlight = [
          ...todayTasks,
          ...highPriorityTasks.where((t) => !todayTasks.contains(t)),
          ...tasks.where((t) =>
              t.status != 'completed' &&
              !todayTasks.contains(t) &&
              !highPriorityTasks.contains(t)),
        ].take(4).toList();

        final filteredRecent = tasks.where((t) {
          final dt = t.dueAt?.toLocal() ?? t.createdAt.toLocal();
          if (_tableFilter == 'Weekly') return !dt.isBefore(weekStart);
          if (_tableFilter == 'Monthly') return !dt.isBefore(monthStart);
          return true;
        }).take(6).toList();

        return RefreshIndicator(
          onRefresh: () async {
            final res =
                await ref.read(syncServiceProvider).processOutbox(userId);
            ref.read(syncSummaryProvider.notifier).state = res;
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 1080;
              final medium = constraints.maxWidth >= 720;

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Compact header with date, demo loader, and widget customize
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
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              DateFormat('EEEE, d MMM yyyy').format(now),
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
                          icon: const Icon(Icons.auto_awesome, size: 16),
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
                  const SizedBox(height: 14),

                  // Top Bento Row (matches reference layout)
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: _HeroCreateTaskCard(
                            isDark: isDark,
                            onAddTask: () => showQuickAddTaskSheet(context),
                            onAiCapture: () => context.go('/ai'),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          flex: 2,
                          child: Column(
                            children: [
                              _AiFocusPromoCard(
                                onOpenFocus: () => context.go('/focus'),
                                onOpenAi: () => context.go('/ai'),
                              ),
                              const SizedBox(height: 12),
                              _KpiMiniSummaryCard(
                                isDark: isDark,
                                todayCount: todayTasks.length,
                                overdueCount: overdueTasks.length,
                                upcomingCount: upcomingTasks.length,
                                completedCount: completedTasks.length,
                                highPriorityCount: highPriorityTasks.length,
                                onTapTasks: () => context.go('/tasks'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          flex: 3,
                          child: _TodayTaskStackCard(
                            isDark: isDark,
                            tasks: todaySpotlight,
                            todayCount: todayTasks.length,
                            onOpenTasks: () => context.go('/tasks'),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          flex: 3,
                          child: _ActiveProjectsColumn(
                            db: db,
                            userId: userId,
                            tasks: tasks,
                            isDark: isDark,
                            onSeeMore: () => context.go('/projects'),
                          ),
                        ),
                      ],
                    )
                  else ...[
                    if (medium)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _HeroCreateTaskCard(
                              isDark: isDark,
                              onAddTask: () => showQuickAddTaskSheet(context),
                              onAiCapture: () => context.go('/ai'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _TodayTaskStackCard(
                              isDark: isDark,
                              tasks: todaySpotlight,
                              todayCount: todayTasks.length,
                              onOpenTasks: () => context.go('/tasks'),
                            ),
                          ),
                        ],
                      )
                    else ...[
                      _HeroCreateTaskCard(
                        isDark: isDark,
                        onAddTask: () => showQuickAddTaskSheet(context),
                        onAiCapture: () => context.go('/ai'),
                      ),
                      const SizedBox(height: 12),
                      _TodayTaskStackCard(
                        isDark: isDark,
                        tasks: todaySpotlight,
                        todayCount: todayTasks.length,
                        onOpenTasks: () => context.go('/tasks'),
                      ),
                    ],
                    const SizedBox(height: 12),
                    _KpiMiniSummaryCard(
                      isDark: isDark,
                      todayCount: todayTasks.length,
                      overdueCount: overdueTasks.length,
                      upcomingCount: upcomingTasks.length,
                      completedCount: completedTasks.length,
                      highPriorityCount: highPriorityTasks.length,
                      onTapTasks: () => context.go('/tasks'),
                    ),
                    const SizedBox(height: 12),
                    _ActiveProjectsColumn(
                      db: db,
                      userId: userId,
                      tasks: tasks,
                      isDark: isDark,
                      onSeeMore: () => context.go('/projects'),
                    ),
                  ],

                  const SizedBox(height: 14),

                  // Bottom Bento Row: Recent Tasks Table + Insights / Modules
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 7,
                          child: _RecentTasksTableCard(
                            isDark: isDark,
                            tasks: filteredRecent,
                            selectedFilter: _tableFilter,
                            onFilterChanged: (f) =>
                                setState(() => _tableFilter = f),
                            onOpenTasks: () => context.go('/tasks'),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          flex: 4,
                          child: _InsightsAndModulesCard(
                            db: db,
                            userId: userId,
                            isDark: isDark,
                            tasks: tasks,
                            syncStatus: syncSummary.status.name.toUpperCase(),
                            pendingOps: syncSummary.pendingOps,
                            lastBackup: lastBackup,
                            hiddenWidgets: _hiddenWidgets,
                            onOpenResearch: () => context.go('/research'),
                            onOpenHabits: () => context.go('/habits'),
                            onOpenBackup: () => context.go('/backup'),
                            onOpenAnalytics: () => context.go('/analytics'),
                          ),
                        ),
                      ],
                    )
                  else ...[
                    _RecentTasksTableCard(
                      isDark: isDark,
                      tasks: filteredRecent,
                      selectedFilter: _tableFilter,
                      onFilterChanged: (f) => setState(() => _tableFilter = f),
                      onOpenTasks: () => context.go('/tasks'),
                    ),
                    const SizedBox(height: 12),
                    _InsightsAndModulesCard(
                      db: db,
                      userId: userId,
                      isDark: isDark,
                      tasks: tasks,
                      syncStatus: syncSummary.status.name.toUpperCase(),
                      pendingOps: syncSummary.pendingOps,
                      lastBackup: lastBackup,
                      hiddenWidgets: _hiddenWidgets,
                      onOpenResearch: () => context.go('/research'),
                      onOpenHabits: () => context.go('/habits'),
                      onOpenBackup: () => context.go('/backup'),
                      onOpenAnalytics: () => context.go('/analytics'),
                    ),
                  ],
                ],
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _showCustomizeDialog(BuildContext context) async {
    const options = {
      'kpis': 'KPI Summary',
      'sync': 'Sync & GitHub Backup',
      'research': 'Research Manuscripts',
      'habits': 'Habits Today',
    };
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Customize Dashboard Widgets'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: options.entries.map((e) {
              final visible = !_hiddenWidgets.contains(e.key);
              return CheckboxListTile(
                value: visible,
                title: Text(e.value),
                onChanged: (v) {
                  setDialog(() {
                    if (v == true) {
                      _hiddenWidgets.remove(e.key);
                    } else {
                      _hiddenWidgets.add(e.key);
                    }
                  });
                  setState(() {});
                },
              );
            }).toList(),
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

class _HeroCreateTaskCard extends StatelessWidget {
  const _HeroCreateTaskCard({
    required this.isDark,
    required this.onAddTask,
    required this.onAiCapture,
  });

  final bool isDark;
  final VoidCallback onAddTask;
  final VoidCallback onAiCapture;

  @override
  Widget build(BuildContext context) {
    final border = isDark ? AppTokens.darkBorder : AppTokens.lightBorder;
    final boxBg = isDark ? const Color(0xFF0E1426) : AppTokens.lightBackground;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 112,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: boxBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          height: 10,
                          width: 90,
                          decoration: BoxDecoration(
                            color: AppTokens.darkAccent.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          height: 8,
                          decoration: BoxDecoration(
                            color: Colors.grey.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          height: 8,
                          width: 110,
                          decoration: BoxDecoration(
                            color: Colors.grey.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 48,
                    decoration: BoxDecoration(
                      color: AppTokens.primaryIndigo.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: AppTokens.primaryIndigo.withValues(alpha: 0.35)),
                    ),
                    child: const Center(
                      child: Icon(Icons.add_task_rounded,
                          color: AppTokens.darkAccent, size: 22),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Create new task',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Skillfully organize tasks, set priorities, and sync with your workspace.',
              style: Theme.of(context).textTheme.bodySmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onAddTask,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTokens.darkAccent,
                      foregroundColor: const Color(0xFF06201E),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.add, size: 17),
                    label: const Text(
                      'Add new task',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: onAiCapture,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text('Smart AI'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AiFocusPromoCard extends StatelessWidget {
  const _AiFocusPromoCard({
    required this.onOpenFocus,
    required this.onOpenAi,
  });

  final VoidCallback onOpenFocus;
  final VoidCallback onOpenAi;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3B82F6), Color(0xFF4F46E5)],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_awesome, color: Colors.white, size: 18),
              SizedBox(width: 6),
              Text(
                'TaskSync AI & Focus',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Natural-language capture & Pomodoro focus sessions.',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              ElevatedButton(
                onPressed: onOpenFocus,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF1E293B),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  textStyle: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700),
                ),
                child: const Text('Start Focus'),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: onOpenAi,
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                child: const Text('AI Parse', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KpiMiniSummaryCard extends StatelessWidget {
  const _KpiMiniSummaryCard({
    required this.isDark,
    required this.todayCount,
    required this.overdueCount,
    required this.upcomingCount,
    required this.completedCount,
    required this.highPriorityCount,
    required this.onTapTasks,
  });

  final bool isDark;
  final int todayCount;
  final int overdueCount;
  final int upcomingCount;
  final int completedCount;
  final int highPriorityCount;
  final VoidCallback onTapTasks;

  @override
  Widget build(BuildContext context) {
    final total = todayCount + overdueCount + upcomingCount + completedCount;
    final pct = total > 0 ? (completedCount / total).clamp(0.0, 1.0) : 0.0;

    return Card(
      child: InkWell(
        onTap: onTapTasks,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('Task Overview',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  const Spacer(),
                  Text('${(pct * 100).round()}% done',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTokens.darkAccent)),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 6,
                  color: AppTokens.darkAccent,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _MiniStatBadge(
                      label: "Today's Tasks",
                      value: todayCount,
                      color: AppTokens.darkAccent),
                  _MiniStatBadge(
                      label: 'Overdue',
                      value: overdueCount,
                      color: AppTokens.error),
                  _MiniStatBadge(
                      label: 'Upcoming',
                      value: upcomingCount,
                      color: AppTokens.info),
                  _MiniStatBadge(
                      label: 'Completed',
                      value: completedCount,
                      color: AppTokens.success),
                  _MiniStatBadge(
                      label: 'High Priority',
                      value: highPriorityCount,
                      color: AppTokens.warning),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniStatBadge extends StatelessWidget {
  const _MiniStatBadge({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$value $label',
        style:
            TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
}

class _TodayTaskStackCard extends StatelessWidget {
  const _TodayTaskStackCard({
    required this.isDark,
    required this.tasks,
    required this.todayCount,
    required this.onOpenTasks,
  });

  final bool isDark;
  final List<LocalTask> tasks;
  final int todayCount;
  final VoidCallback onOpenTasks;

  @override
  Widget build(BuildContext context) {
    final tintColors = [
      const Color(0xFF10B981),
      const Color(0xFF64748B),
      const Color(0xFFF59E0B),
      const Color(0xFFA855F7),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Today Task',
                        style: TextStyle(
                            fontSize: 15.5, fontWeight: FontWeight.w700)),
                    Text('$todayCount due today',
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Open Tasks',
                  onPressed: onOpenTasks,
                  icon: const Icon(Icons.north_east, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (tasks.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Text(
                    'All caught up! Add a task to get started.',
                    style: Theme.of(context).textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              ...List.generate(tasks.length, (i) {
                final t = tasks[i];
                final tint = tintColors[i % tintColors.length];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    onTap: onOpenTasks,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: tint.withValues(alpha: isDark ? 0.18 : 0.10),
                        borderRadius: BorderRadius.circular(10),
                        border:
                            Border.all(color: tint.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${t.categoryName} • ${t.priority.toUpperCase()}'
                                  '${t.dueAt != null ? ' • ${DateFormat('HH:mm').format(t.dueAt!.toLocal())}' : ''}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _ActiveProjectsColumn extends StatelessWidget {
  const _ActiveProjectsColumn({
    required this.db,
    required this.userId,
    required this.tasks,
    required this.isDark,
    required this.onSeeMore,
  });

  final AppDatabase db;
  final String userId;
  final List<LocalTask> tasks;
  final bool isDark;
  final VoidCallback onSeeMore;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<LocalProject>>(
      stream: (db.select(db.localProjects)
            ..where((p) => p.userId.equals(userId) & p.isDeleted.equals(false)))
          .watch(),
      builder: (context, snap) {
        final projects = snap.data ?? const <LocalProject>[];
        final topProjects = projects.take(2).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Active projects (${projects.length})',
                  style: const TextStyle(
                      fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                TextButton(
                  onPressed: onSeeMore,
                  child: const Text('See more', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (topProjects.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('No active projects yet',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(
                        'Organize related tasks into Projects, Kanban, and Gantt timelines.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: onSeeMore,
                        icon: const Icon(Icons.create_new_folder_outlined,
                            size: 16),
                        label: const Text('Open Projects'),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...List.generate(topProjects.length, (i) {
                final p = topProjects[i];
                final pTasks =
                    tasks.where((t) => t.projectId == p.id).toList();
                final done =
                    pTasks.where((t) => t.status == 'completed').length;
                final pct = pTasks.isNotEmpty
                    ? (done / pTasks.length * 100).round()
                    : p.progressPct;
                final barColor = i == 0
                    ? AppTokens.darkAccent
                    : const Color(0xFFD946EF);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: InkWell(
                      onTap: onSeeMore,
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor:
                                      barColor.withValues(alpha: 0.18),
                                  child: Icon(Icons.folder_rounded,
                                      size: 17, color: barColor),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(p.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13.5)),
                                      Text(
                                        p.description.isEmpty
                                            ? '${pTasks.length} linked tasks'
                                            : p.description,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Text('$pct% complete',
                                    style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600)),
                                const Spacer(),
                                Text(p.status.toUpperCase(),
                                    style:
                                        Theme.of(context).textTheme.bodySmall),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: (pct / 100.0).clamp(0.0, 1.0),
                                minHeight: 6,
                                color: barColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}

class _RecentTasksTableCard extends StatelessWidget {
  const _RecentTasksTableCard({
    required this.isDark,
    required this.tasks,
    required this.selectedFilter,
    required this.onFilterChanged,
    required this.onOpenTasks,
  });

  final bool isDark;
  final List<LocalTask> tasks;
  final String selectedFilter;
  final ValueChanged<String> onFilterChanged;
  final VoidCallback onOpenTasks;

  @override
  Widget build(BuildContext context) {
    const filters = ['All time', 'Monthly', 'Weekly'];
    final avatarColors = [
      const Color(0xFFF59E0B),
      const Color(0xFF10B981),
      const Color(0xFF3B82F6),
      const Color(0xFFA855F7),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('Recent Tasks',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const Spacer(),
                Wrap(
                  spacing: 6,
                  children: filters.map((f) {
                    final selected = f == selectedFilter;
                    return ChoiceChip(
                      label: Text(f, style: const TextStyle(fontSize: 11.5)),
                      selected: selected,
                      selectedColor: const Color(0xFFC026D3),
                      labelStyle: TextStyle(
                        color: selected ? Colors.white : null,
                        fontWeight: selected ? FontWeight.w600 : null,
                      ),
                      onSelected: (_) => onFilterChanged(f),
                    );
                  }).toList(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (tasks.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'No tasks recorded in this window yet.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              )
            else
              ...List.generate(tasks.length, (i) {
                final t = tasks[i];
                final badgeColor = avatarColors[i % avatarColors.length];
                final initials = t.title.trim().isNotEmpty
                    ? t.title.trim().substring(0, 1).toUpperCase()
                    : 'T';
                final dueText = t.dueAt != null
                    ? DateFormat('dd MMM yyyy').format(t.dueAt!.toLocal())
                    : 'No due date';

                return InkWell(
                  onTap: onOpenTasks,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        vertical: 8, horizontal: 4),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: badgeColor,
                          child: Text(initials,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 3,
                          child: Text(
                            t.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 13.5),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            t.categoryName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            dueText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTokens.priorityColor(t.priority)
                                .withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            t.priority.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppTokens.priorityColor(t.priority),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _InsightsAndModulesCard extends StatelessWidget {
  const _InsightsAndModulesCard({
    required this.db,
    required this.userId,
    required this.isDark,
    required this.tasks,
    required this.syncStatus,
    required this.pendingOps,
    required this.lastBackup,
    required this.hiddenWidgets,
    required this.onOpenResearch,
    required this.onOpenHabits,
    required this.onOpenBackup,
    required this.onOpenAnalytics,
  });

  final AppDatabase db;
  final String userId;
  final bool isDark;
  final List<LocalTask> tasks;
  final String syncStatus;
  final int pendingOps;
  final DateTime? lastBackup;
  final Set<String> hiddenWidgets;
  final VoidCallback onOpenResearch;
  final VoidCallback onOpenHabits;
  final VoidCallback onOpenBackup;
  final VoidCallback onOpenAnalytics;

  @override
  Widget build(BuildContext context) {
    final todayKey = DateTime.now().toIso8601String().substring(0, 10);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Emphasize Key Details',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Live telemetry across research manuscripts, daily habits, and encrypted backups.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            if (!hiddenWidgets.contains('research'))
              StreamBuilder<List<LocalManuscript>>(
                stream: (db.select(db.localManuscripts)
                      ..where((m) => m.userId.equals(userId)))
                    .watch(),
                builder: (_, snap) {
                  final list = snap.data ?? const <LocalManuscript>[];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.science_outlined,
                        color: AppTokens.darkAccent),
                    title: Text('Research Manuscripts (${list.length})',
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 13.5)),
                    subtitle: Text(
                      list.isEmpty
                          ? 'Track papers, revisions & experiments'
                          : list.first.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: TextButton(
                        onPressed: onOpenResearch, child: const Text('Open')),
                  );
                },
              ),
            if (!hiddenWidgets.contains('habits'))
              StreamBuilder<List<LocalHabit>>(
                stream: (db.select(db.localHabits)
                      ..where((h) =>
                          h.userId.equals(userId) & h.isDeleted.equals(false)))
                    .watch(),
                builder: (_, snap) {
                  final habits = snap.data ?? const <LocalHabit>[];
                  final done = habits
                      .where((h) => h.completedDatesJson.contains(todayKey))
                      .length;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.local_fire_department_outlined,
                        color: Colors.deepOrange),
                    title: Text('Habits Today: $done / ${habits.length}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 13.5)),
                    subtitle: const Text('Maintain daily streaks & heatmaps'),
                    trailing: TextButton(
                        onPressed: onOpenHabits, child: const Text('Track')),
                  );
                },
              ),
            if (!hiddenWidgets.contains('sync'))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.cloud_sync_outlined,
                    color: AppTokens.info),
                title: Text('Sync: $syncStatus ($pendingOps pending)',
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13.5)),
                subtitle: Text(lastBackup == null
                    ? 'Last GitHub Backup: Not run yet'
                    : 'Last Backup: ${lastBackup!.toLocal().toString().substring(0, 16)}'),
                trailing: TextButton(
                    onPressed: onOpenBackup, child: const Text('Backup')),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onOpenAnalytics,
                    child: const Text('Analytics'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: onOpenResearch,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTokens.primaryIndigo,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Continue'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

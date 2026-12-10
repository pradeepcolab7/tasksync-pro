import 'dart:convert';
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';
import 'package:uuid/uuid.dart';
import '../../../app/providers.dart';
import '../../../core/database/local_database.dart';
import '../../../core/services/export_service.dart';
import '../../../core/theme/app_theme.dart';
import 'quick_add_sheet.dart';

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  String _filter = 'All';
  String _priorityFilter = 'all';
  String _sortBy = 'due'; // due | priority | title | newest
  bool _eisenhowerView = false;
  bool _showRecycleBin = false;

  static const _filters = [
    'All',
    'Today',
    'Tomorrow',
    'This Week',
    'Overdue',
    'Upcoming',
    'Completed',
  ];

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final userId = ref.watch(currentUserIdProvider);
    final searchQuery = ref.watch(globalSearchQueryProvider).toLowerCase();

    return StreamBuilder<List<LocalTask>>(
      stream: (db.select(db.localTasks)
            ..where((t) =>
                t.userId.equals(userId) & t.isDeleted.equals(_showRecycleBin)))
          .watch(),
      builder: (context, snap) {
        final allTasks = snap.data ?? const <LocalTask>[];
        final filtered = _applyFilters(allTasks, searchQuery);

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _filters
                            .map((f) => Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    label: Text(f),
                                    selected: _filter == f && !_showRecycleBin,
                                    onSelected: (_) => setState(() {
                                      _filter = f;
                                      _showRecycleBin = false;
                                    }),
                                  ),
                                ))
                            .toList(),
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Sort Tasks',
                    icon: const Icon(Icons.sort),
                    onSelected: (s) => setState(() => _sortBy = s),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'due', child: Text('Sort: Due Date')),
                      PopupMenuItem(
                          value: 'priority', child: Text('Sort: Priority')),
                      PopupMenuItem(
                          value: 'title', child: Text('Sort: Title A-Z')),
                      PopupMenuItem(
                          value: 'newest', child: Text('Sort: Newest')),
                    ],
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Filter by Priority',
                    icon: const Icon(Icons.filter_list),
                    onSelected: (p) => setState(() => _priorityFilter = p),
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                          value: 'all', child: Text('Priority: All')),
                      PopupMenuItem(
                          value: 'critical', child: Text('Priority: Critical')),
                      PopupMenuItem(
                          value: 'urgent', child: Text('Priority: Urgent')),
                      PopupMenuItem(
                          value: 'high', child: Text('Priority: High')),
                      PopupMenuItem(
                          value: 'medium', child: Text('Priority: Medium')),
                      PopupMenuItem(value: 'low', child: Text('Priority: Low')),
                    ],
                  ),
                  IconButton(
                    tooltip: 'Eisenhower Priority Matrix',
                    icon: Icon(_eisenhowerView
                        ? Icons.view_list
                        : Icons.grid_view_rounded),
                    onPressed: () =>
                        setState(() => _eisenhowerView = !_eisenhowerView),
                  ),
                  IconButton(
                    tooltip: 'Recycle Bin',
                    icon: Icon(_showRecycleBin
                        ? Icons.restore_from_trash
                        : Icons.delete_outline),
                    onPressed: () =>
                        setState(() => _showRecycleBin = !_showRecycleBin),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Export Tasks',
                    icon: const Icon(Icons.download),
                    onSelected: (fmt) => _exportTasks(context, filtered, fmt),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'pdf', child: Text('Export PDF')),
                      PopupMenuItem(value: 'csv', child: Text('Export CSV')),
                      PopupMenuItem(
                          value: 'xlsx', child: Text('Export Excel (.xlsx)')),
                      PopupMenuItem(value: 'json', child: Text('Export JSON')),
                    ],
                  ),
                ],
              ),
            ),
            if (searchQuery.isNotEmpty)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(
                  children: [
                    Chip(
                      label: Text('Search: "$searchQuery"'),
                      onDeleted: () => ref
                          .read(globalSearchQueryProvider.notifier)
                          .state = '',
                    ),
                  ],
                ),
              ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.task_alt,
                              size: 52, color: Colors.grey),
                          const SizedBox(height: 8),
                          Text(_showRecycleBin
                              ? 'Recycle bin is empty'
                              : 'No tasks match "$_filter"'),
                          const SizedBox(height: 12),
                          if (!_showRecycleBin)
                            FilledButton.icon(
                              onPressed: () => showQuickAddTaskSheet(context),
                              icon: const Icon(Icons.add),
                              label: const Text('Create Task'),
                            ),
                        ],
                      ),
                    )
                  : _eisenhowerView
                      ? _buildEisenhowerMatrix(filtered)
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: filtered.length,
                          itemBuilder: (ctx, i) =>
                              _buildTaskCard(ctx, db, filtered[i]),
                        ),
            ),
          ],
        );
      },
    );
  }

  List<LocalTask> _applyFilters(List<LocalTask> items, String search) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final tomorrowStart = todayStart.add(const Duration(days: 1));
    final dayAfter = tomorrowStart.add(const Duration(days: 1));
    final weekEnd = todayStart.add(const Duration(days: 7));

    final filtered = items.where((t) {
      if (search.isNotEmpty &&
          !t.title.toLowerCase().contains(search) &&
          !t.description.toLowerCase().contains(search) &&
          !t.categoryName.toLowerCase().contains(search)) {
        return false;
      }
      if (_showRecycleBin) return true;
      if (_priorityFilter != 'all' && t.priority != _priorityFilter) {
        return false;
      }

      switch (_filter) {
        case 'Today':
          return t.dueAt != null &&
              !t.dueAt!.toLocal().isBefore(todayStart) &&
              t.dueAt!.toLocal().isBefore(tomorrowStart);
        case 'Tomorrow':
          return t.dueAt != null &&
              !t.dueAt!.toLocal().isBefore(tomorrowStart) &&
              t.dueAt!.toLocal().isBefore(dayAfter);
        case 'This Week':
          return t.dueAt != null &&
              !t.dueAt!.toLocal().isBefore(todayStart) &&
              t.dueAt!.toLocal().isBefore(weekEnd);
        case 'Overdue':
          return t.status != 'completed' &&
              t.dueAt != null &&
              t.dueAt!.toLocal().isBefore(todayStart);
        case 'Upcoming':
          return t.status != 'completed' &&
              t.dueAt != null &&
              !t.dueAt!.toLocal().isBefore(tomorrowStart);
        case 'Completed':
          return t.status == 'completed';
        default:
          return true;
      }
    }).toList();

    int priorityRank(String p) => switch (p) {
          'critical' => 0,
          'urgent' => 1,
          'high' => 2,
          'medium' => 3,
          _ => 4,
        };

    filtered.sort((a, b) {
      switch (_sortBy) {
        case 'priority':
          return priorityRank(a.priority).compareTo(priorityRank(b.priority));
        case 'title':
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        case 'newest':
          return b.createdAt.compareTo(a.createdAt);
        case 'due':
        default:
          if (a.dueAt == null && b.dueAt == null) return 0;
          if (a.dueAt == null) return 1;
          if (b.dueAt == null) return -1;
          return a.dueAt!.compareTo(b.dueAt!);
      }
    });
    return filtered;
  }

  Widget _buildTaskCard(BuildContext context, AppDatabase db, LocalTask t) {
    final isDone = t.status == 'completed';
    final pColor = AppTokens.priorityColor(t.priority);
    int subTotal = 0;
    int subDone = 0;
    try {
      final list = jsonDecode(t.subtasksJson) as List;
      subTotal = list.length;
      subDone = list.where((e) => (e as Map)['done'] == true).length;
    } catch (_) {}

    return Card(
      child: ListTile(
        onTap: () => showQuickAddTaskSheet(context, existingTask: t),
        leading: Checkbox(
          value: isDone,
          activeColor: pColor,
          onChanged: (checked) async {
            await (db.update(db.localTasks)..where((r) => r.id.equals(t.id)))
                .write(LocalTasksCompanion(
              status: Value(checked == true ? 'completed' : 'pending'),
              progressPct: Value(checked == true ? 100 : 0),
              completedAt:
                  Value(checked == true ? DateTime.now().toUtc() : null),
            ));
          },
        ),
        title: Text(
          t.title,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            decoration: isDone ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(
          '${t.categoryName} • ${t.priority.toUpperCase()} • ${t.status.replaceAll('_', ' ')}'
          '${t.dueAt != null ? ' • Due ${t.dueAt!.toLocal().toString().substring(0, 16)}' : ''}'
          '${subTotal > 0 ? ' • Subtasks $subDone/$subTotal' : ''}',
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (action) async {
            if (action == 'edit') {
              await showQuickAddTaskSheet(context, existingTask: t);
            } else if (action == 'duplicate') {
              await db.into(db.localTasks).insert(LocalTasksCompanion.insert(
                    id: const Uuid().v4(),
                    userId: t.userId,
                    workspaceId: t.workspaceId,
                    categoryName: Value(t.categoryName),
                    title: '${t.title} (Copy)',
                    description: Value(t.description),
                    priority: Value(t.priority),
                    dueAt: Value(t.dueAt),
                  ));
            } else if (action == 'delete') {
              await (db.update(db.localTasks)..where((r) => r.id.equals(t.id)))
                  .write(const LocalTasksCompanion(isDeleted: Value(true)));
            } else if (action == 'restore') {
              await (db.update(db.localTasks)..where((r) => r.id.equals(t.id)))
                  .write(const LocalTasksCompanion(isDeleted: Value(false)));
            }
          },
          itemBuilder: (_) => [
            if (!_showRecycleBin) ...const [
              PopupMenuItem(value: 'edit', child: Text('Edit Task')),
              PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
              PopupMenuItem(
                  value: 'delete', child: Text('Move to Recycle Bin')),
            ] else
              const PopupMenuItem(
                  value: 'restore', child: Text('Restore Task')),
          ],
        ),
      ),
    );
  }

  Widget _buildEisenhowerMatrix(List<LocalTask> tasks) {
    final doFirst = tasks
        .where((t) => ['critical', 'urgent'].contains(t.priority))
        .toList();
    final schedule = tasks.where((t) => t.priority == 'high').toList();
    final delegate = tasks.where((t) => t.priority == 'medium').toList();
    final eliminate = tasks.where((t) => t.priority == 'low').toList();

    Widget quadrant(String title, Color color, List<LocalTask> items) => Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style:
                        TextStyle(fontWeight: FontWeight.bold, color: color)),
                const Divider(),
                Expanded(
                  child: ListView(
                    children: items
                        .map((t) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Text('• ${t.title}',
                                  maxLines: 1, overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
        );

    return GridView.count(
      padding: const EdgeInsets.all(16),
      crossAxisCount: MediaQuery.sizeOf(context).width > 700 ? 2 : 1,
      childAspectRatio: 1.5,
      children: [
        quadrant('Q1: Do First (Critical / Urgent)', Colors.redAccent, doFirst),
        quadrant(
            'Q2: Schedule (High Priority)', const Color(0xFF0D9488), schedule),
        quadrant('Q3: Delegate (Medium Priority)', Colors.orange, delegate),
        quadrant('Q4: Eliminate / Defer (Low)', Colors.grey, eliminate),
      ],
    );
  }

  Future<void> _exportTasks(
      BuildContext context, List<LocalTask> tasks, String format) async {
    if (format == 'pdf') {
      final bytes = await ExportService.exportTasksPdf(tasks);
      await Printing.layoutPdf(onLayout: (_) async => bytes);
      return;
    }
    final String preview = switch (format) {
      'csv' => ExportService.exportTasksCsv(tasks),
      'json' => ExportService.exportTasksJson(tasks),
      'xlsx' =>
        'XLSX binary generated (${ExportService.exportTasksXlsx(tasks).length} bytes) with formula-injection protection.',
      _ => '',
    };
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Export Preview (${format.toUpperCase()})'),
        content: SizedBox(
          width: 500,
          child: SingleChildScrollView(child: SelectableText(preview)),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

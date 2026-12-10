import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../app/providers.dart';
import '../../../core/database/local_database.dart';

class ProjectsScreen extends ConsumerStatefulWidget {
  const ProjectsScreen({super.key});

  @override
  ConsumerState<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends ConsumerState<ProjectsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  static const _kanbanColumns = [
    'Backlog',
    'Pending',
    'In Progress',
    'Under Review',
    'Completed',
  ];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final userId = ref.watch(currentUserIdProvider);
    final wsId = ref.watch(activeWorkspaceIdProvider);

    return Column(
      children: [
        TabBar(
          controller: _tabCtrl,
          tabs: const [
            Tab(icon: Icon(Icons.folder_outlined), text: 'Projects'),
            Tab(icon: Icon(Icons.view_kanban_outlined), text: 'Kanban Board'),
            Tab(icon: Icon(Icons.timeline), text: 'Gantt Chart'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabCtrl,
            children: [
              _buildProjectsList(db, userId, wsId),
              _buildKanbanBoard(db, userId),
              _buildGanttChart(db, userId),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProjectsList(AppDatabase db, String userId, String wsId) {
    return StreamBuilder<List<LocalProject>>(
      stream: (db.select(db.localProjects)
            ..where((p) => p.userId.equals(userId) & p.isDeleted.equals(false)))
          .watch(),
      builder: (context, snap) {
        final projects = snap.data ?? const <LocalProject>[];
        return Scaffold(
          body: projects.isEmpty
              ? const Center(
                  child: Text('No projects yet. Tap + to create one.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: projects.length,
                  itemBuilder: (_, i) {
                    final p = projects[i];
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFF0F4C81),
                          child: Icon(Icons.folder, color: Colors.white),
                        ),
                        title: Text(p.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (p.description.isNotEmpty) Text(p.description),
                            const SizedBox(height: 6),
                            LinearProgressIndicator(
                                value: p.progressPct / 100.0),
                          ],
                        ),
                        trailing: Text('${p.progressPct}%'),
                      ),
                    );
                  },
                ),
          floatingActionButton: FloatingActionButton.small(
            heroTag: 'add_project_btn',
            onPressed: () => _createProjectDialog(context, db, userId, wsId),
            child: const Icon(Icons.create_new_folder),
          ),
        );
      },
    );
  }

  Widget _buildKanbanBoard(AppDatabase db, String userId) {
    return StreamBuilder<List<LocalTask>>(
      stream: (db.select(db.localTasks)
            ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false)))
          .watch(),
      builder: (context, snap) {
        final tasks = snap.data ?? const <LocalTask>[];
        return ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(16),
          itemCount: _kanbanColumns.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (context, colIdx) {
            final col = _kanbanColumns[colIdx];
            final colTasks = tasks.where((t) => t.kanbanColumn == col).toList();
            return SizedBox(
              width: 280,
              child: Card(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Text(col,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                          const Spacer(),
                          CircleAvatar(
                            radius: 12,
                            child: Text('${colTasks.length}',
                                style: const TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: DragTarget<LocalTask>(
                        onAcceptWithDetails: (details) async {
                          final task = details.data;
                          final newStatus =
                              col.toLowerCase().replaceAll(' ', '_');
                          await (db.update(db.localTasks)
                                ..where((r) => r.id.equals(task.id)))
                              .write(LocalTasksCompanion(
                            kanbanColumn: Value(col),
                            status: Value(newStatus),
                            progressPct: Value(
                                col == 'Completed' ? 100 : task.progressPct),
                          ));
                        },
                        builder: (ctx, candidate, _) => ListView.builder(
                          padding: const EdgeInsets.all(8),
                          itemCount: colTasks.length,
                          itemBuilder: (_, idx) {
                            final t = colTasks[idx];
                            final card = Card(
                              elevation: 1,
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(t.title,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600)),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${t.categoryName} • ${t.priority.toUpperCase()}',
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            );
                            return Draggable<LocalTask>(
                              data: t,
                              feedback: SizedBox(
                                  width: 250, child: Material(child: card)),
                              childWhenDragging:
                                  Opacity(opacity: 0.4, child: card),
                              child: card,
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildGanttChart(AppDatabase db, String userId) {
    return StreamBuilder<List<LocalTask>>(
      stream: (db.select(db.localTasks)
            ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false)))
          .watch(),
      builder: (context, snap) {
        final tasks = (snap.data ?? const <LocalTask>[])
            .where((t) => t.dueAt != null)
            .toList();
        if (tasks.isEmpty) {
          return const Center(
              child:
                  Text('Add tasks with due dates to view the Gantt timeline.'));
        }
        final now = DateTime.now();
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: tasks.length,
          itemBuilder: (_, i) {
            final t = tasks[i];
            final start = (t.startAt ?? t.createdAt).toLocal();
            final end = t.dueAt!.toLocal();
            final totalDays = end.difference(start).inDays.clamp(1, 60);
            final isDelayed = t.status != 'completed' && end.isBefore(now);

            return Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(t.title,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                        if (isDelayed)
                          const Chip(
                            label:
                                Text('DELAYED', style: TextStyle(fontSize: 10)),
                            backgroundColor: Color(0xFFFEE2E2),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${start.toString().substring(0, 10)} → ${end.toString().substring(0, 10)} ($totalDays d)',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: (t.progressPct / 100.0).clamp(0.0, 1.0),
                      color: isDelayed
                          ? Colors.redAccent
                          : const Color(0xFF0D9488),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _createProjectDialog(
    BuildContext context,
    AppDatabase db,
    String userId,
    String wsId,
  ) async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Project'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Project Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              decoration:
                  const InputDecoration(labelText: 'Objectives / Scope'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              await db.into(db.localProjects).insert(
                    LocalProjectsCompanion.insert(
                      id: const Uuid().v4(),
                      userId: userId,
                      workspaceId: wsId,
                      name: nameCtrl.text.trim(),
                      description: Value(descCtrl.text.trim()),
                    ),
                  );
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }
}

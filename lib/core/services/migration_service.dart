import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../database/local_database.dart';

class LocalMigrationPreview {
  final int tasks;
  final int projects;
  final int notes;
  final int habits;
  final int goals;
  final int manuscripts;

  const LocalMigrationPreview({
    required this.tasks,
    required this.projects,
    required this.notes,
    required this.habits,
    required this.goals,
    required this.manuscripts,
  });

  int get total => tasks + projects + notes + habits + goals + manuscripts;
}

class MigrationService {
  MigrationService._();

  static const _uuid = Uuid();

  static Future<LocalMigrationPreview> previewLocalDefault(
      AppDatabase db) async {
    const src = 'local-user-default';
    final tasks = await (db.select(db.localTasks)
          ..where((t) => t.userId.equals(src) & t.isDeleted.equals(false)))
        .get();
    final projects = await (db.select(db.localProjects)
          ..where((p) => p.userId.equals(src) & p.isDeleted.equals(false)))
        .get();
    final notes = await (db.select(db.localNotes)
          ..where((n) => n.userId.equals(src) & n.isDeleted.equals(false)))
        .get();
    final habits = await (db.select(db.localHabits)
          ..where((h) => h.userId.equals(src) & h.isDeleted.equals(false)))
        .get();
    final goals = await (db.select(db.localGoals)
          ..where((g) => g.userId.equals(src) & g.isDeleted.equals(false)))
        .get();
    final manuscripts = await (db.select(db.localManuscripts)
          ..where((m) => m.userId.equals(src)))
        .get();

    return LocalMigrationPreview(
      tasks: tasks.length,
      projects: projects.length,
      notes: notes.length,
      habits: habits.length,
      goals: goals.length,
      manuscripts: manuscripts.length,
    );
  }

  /// Copies local-user-default records into the authenticated user's partition
  /// inside a transaction, keeping the original local-user-default records intact
  /// as a recoverable backup.
  static Future<int> copyLocalDefaultToUser({
    required AppDatabase db,
    required String targetUserId,
    required String targetWorkspaceId,
  }) async {
    const src = 'local-user-default';
    int copied = 0;

    await db.transaction(() async {
      final tasks = await (db.select(db.localTasks)
            ..where((t) => t.userId.equals(src) & t.isDeleted.equals(false)))
          .get();
      for (final t in tasks) {
        await db.into(db.localTasks).insert(
              LocalTasksCompanion.insert(
                id: _uuid.v4(),
                userId: targetUserId,
                workspaceId: targetWorkspaceId,
                categoryName: Value(t.categoryName),
                title: t.title,
                description: Value(t.description),
                priority: Value(t.priority),
                status: Value(t.status),
                dueAt: Value(t.dueAt),
                subtasksJson: Value(t.subtasksJson),
                progressPct: Value(t.progressPct),
              ),
            );
        copied++;
      }

      final notes = await (db.select(db.localNotes)
            ..where((n) => n.userId.equals(src) & n.isDeleted.equals(false)))
          .get();
      for (final n in notes) {
        await db.into(db.localNotes).insert(
              LocalNotesCompanion.insert(
                id: _uuid.v4(),
                userId: targetUserId,
                workspaceId: targetWorkspaceId,
                title: n.title,
                content: Value(n.content),
                format: Value(n.format),
                isPinned: Value(n.isPinned),
              ),
            );
        copied++;
      }

      final goals = await (db.select(db.localGoals)
            ..where((g) => g.userId.equals(src) & g.isDeleted.equals(false)))
          .get();
      for (final g in goals) {
        await db.into(db.localGoals).insert(
              LocalGoalsCompanion.insert(
                id: _uuid.v4(),
                userId: targetUserId,
                workspaceId: targetWorkspaceId,
                title: g.title,
                horizon: Value(g.horizon),
                targetValue: Value(g.targetValue),
                currentValue: Value(g.currentValue),
              ),
            );
        copied++;
      }

      final habits = await (db.select(db.localHabits)
            ..where((h) => h.userId.equals(src) & h.isDeleted.equals(false)))
          .get();
      for (final h in habits) {
        await db.into(db.localHabits).insert(
              LocalHabitsCompanion.insert(
                id: _uuid.v4(),
                userId: targetUserId,
                workspaceId: targetWorkspaceId,
                title: h.title,
                frequency: Value(h.frequency),
              ),
            );
        copied++;
      }
    });

    return copied;
  }
}

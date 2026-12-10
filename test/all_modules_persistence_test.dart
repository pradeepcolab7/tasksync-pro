import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasksync_pro/core/database/local_database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('all feature modules persist and update their core records', () async {
    final now = DateTime.utc(2026, 12, 6, 12);

    await db.into(db.localWorkspaces).insert(
          LocalWorkspacesCompanion.insert(
            id: 'ws-test',
            userId: 'user-test',
            name: 'Verification Workspace',
          ),
        );
    await db.into(db.localProjects).insert(
          LocalProjectsCompanion.insert(
            id: 'project-test',
            userId: 'user-test',
            workspaceId: 'ws-test',
            name: 'Verification Project',
          ),
        );
    await db.into(db.localTasks).insert(
          LocalTasksCompanion.insert(
            id: 'task-test',
            userId: 'user-test',
            workspaceId: 'ws-test',
            projectId: const Value('project-test'),
            title: 'Verification Task',
            dueAt: Value(now.add(const Duration(days: 1))),
          ),
        );
    await db.into(db.localCalendarEvents).insert(
          LocalCalendarEventsCompanion.insert(
            id: 'event-test',
            userId: 'user-test',
            workspaceId: 'ws-test',
            title: 'Verification Event',
            startAt: now,
            endAt: now.add(const Duration(hours: 1)),
          ),
        );
    await db.into(db.localNotes).insert(
          LocalNotesCompanion.insert(
            id: 'note-test',
            userId: 'user-test',
            workspaceId: 'ws-test',
            title: 'Verification Note',
            content: const Value('Module persistence test'),
          ),
        );
    await db.into(db.localHabits).insert(
          LocalHabitsCompanion.insert(
            id: 'habit-test',
            userId: 'user-test',
            workspaceId: 'ws-test',
            title: 'Verification Habit',
          ),
        );
    await db.into(db.localGoals).insert(
          LocalGoalsCompanion.insert(
            id: 'goal-test',
            userId: 'user-test',
            workspaceId: 'ws-test',
            title: 'Verification Goal',
          ),
        );
    await db.into(db.localFocusSessions).insert(
          LocalFocusSessionsCompanion.insert(
            id: 'focus-test',
            userId: 'user-test',
            taskId: const Value('task-test'),
            plannedSeconds: 1500,
            startedAt: now,
          ),
        );
    await db.into(db.localManuscripts).insert(
          LocalManuscriptsCompanion.insert(
            id: 'manuscript-test',
            userId: 'user-test',
            workspaceId: 'ws-test',
            title: 'Verification Manuscript',
          ),
        );
    await db.into(db.localSubjects).insert(
          LocalSubjectsCompanion.insert(
            id: 'subject-test',
            userId: 'user-test',
            workspaceId: 'ws-test',
            code: 'CS-TEST',
            title: 'Verification Subject',
          ),
        );

    await (db.update(db.localTasks)
          ..where((task) => task.id.equals('task-test')))
        .write(const LocalTasksCompanion(
      status: Value('completed'),
      progressPct: Value(100),
    ));

    expect(await db.select(db.localWorkspaces).get(), hasLength(1));
    expect(await db.select(db.localProjects).get(), hasLength(1));
    expect(await db.select(db.localCalendarEvents).get(), hasLength(1));
    expect(await db.select(db.localNotes).get(), hasLength(1));
    expect(await db.select(db.localHabits).get(), hasLength(1));
    expect(await db.select(db.localGoals).get(), hasLength(1));
    expect(await db.select(db.localFocusSessions).get(), hasLength(1));
    expect(await db.select(db.localManuscripts).get(), hasLength(1));
    expect(await db.select(db.localSubjects).get(), hasLength(1));

    final task = await (db.select(db.localTasks)
          ..where((row) => row.id.equals('task-test')))
        .getSingle();
    expect(task.status, 'completed');
    expect(task.progressPct, 100);
  });
}

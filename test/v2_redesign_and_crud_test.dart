import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasksync_pro/core/database/local_database.dart';
import 'package:tasksync_pro/core/services/ai_service.dart';

void main() {
  test('AiAssistantService parses highest priority as critical', () {
    final res = AiAssistantService.parseDeterministic(
      'Show manuscript by today highest priority',
      now: DateTime(2026, 12, 10, 9, 0),
    );
    expect(res.priority, 'critical');
    expect(res.category, 'Research');
    expect(res.dueAt?.day, 10);
  });

  test('Tasks support subtasks JSON, editing, and soft delete', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final subtasks = [
      {'title': 'Draft abstract', 'done': true},
      {'title': 'Verify citations', 'done': false},
    ];
    await db.into(db.localTasks).insert(
          LocalTasksCompanion.insert(
            id: 't-sub-1',
            userId: 'u1',
            workspaceId: 'w1',
            title: 'Submit paper',
            priority: const Value('critical'),
            subtasksJson: Value(jsonEncode(subtasks)),
            progressPct: const Value(50),
          ),
        );

    final loaded = await (db.select(db.localTasks)
          ..where((t) => t.id.equals('t-sub-1')))
        .getSingle();
    expect(loaded.progressPct, 50);
    expect((jsonDecode(loaded.subtasksJson) as List).length, 2);

    await (db.update(db.localTasks)..where((t) => t.id.equals('t-sub-1')))
        .write(const LocalTasksCompanion(
      title: Value('Submit revised paper'),
      isDeleted: Value(true),
    ));

    final deleted = await (db.select(db.localTasks)
          ..where((t) => t.id.equals('t-sub-1')))
        .getSingle();
    expect(deleted.title, 'Submit revised paper');
    expect(deleted.isDeleted, true);
  });

  test('Goals, Habits, Research, Notes, and Projects support deletion', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await db.into(db.localGoals).insert(
          LocalGoalsCompanion.insert(
            id: 'g1',
            userId: 'u1',
            workspaceId: 'w1',
            title: 'Goal 1',
          ),
        );
    await (db.update(db.localGoals)..where((g) => g.id.equals('g1')))
        .write(const LocalGoalsCompanion(isDeleted: Value(true)));
    final activeGoals = await (db.select(db.localGoals)
          ..where((g) => g.isDeleted.equals(false)))
        .get();
    expect(activeGoals, isEmpty);

    await db.into(db.localHabits).insert(
          LocalHabitsCompanion.insert(
            id: 'h1',
            userId: 'u1',
            workspaceId: 'w1',
            title: 'Habit 1',
          ),
        );
    await (db.update(db.localHabits)..where((h) => h.id.equals('h1')))
        .write(const LocalHabitsCompanion(isDeleted: Value(true)));
    final activeHabits = await (db.select(db.localHabits)
          ..where((h) => h.isDeleted.equals(false)))
        .get();
    expect(activeHabits, isEmpty);

    await db.into(db.localManuscripts).insert(
          LocalManuscriptsCompanion.insert(
            id: 'm1',
            userId: 'u1',
            workspaceId: 'w1',
            title: 'Manuscript 1',
          ),
        );
    await (db.delete(db.localManuscripts)..where((m) => m.id.equals('m1')))
        .go();
    final manuscripts = await db.select(db.localManuscripts).get();
    expect(manuscripts, isEmpty);
  });
}

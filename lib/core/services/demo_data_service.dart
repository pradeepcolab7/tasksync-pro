import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../database/local_database.dart';

class DemoDataService {
  DemoDataService._();
  static const _uuid = Uuid();

  static const List<String> sampleCategories = [
    'Personal',
    'Research',
    'Teaching',
    'Departmental Work',
    'Meetings',
    'Family',
    'Health and Fitness',
    'Shopping',
    'Finance',
    'Conferences',
    'Publications',
    'Student Projects',
  ];

  static Future<void> seedDemoData({
    required AppDatabase db,
    required String userId,
    required String workspaceId,
  }) async {
    final now = DateTime.now();

    await db.into(db.localWorkspaces).insertOnConflictUpdate(
          LocalWorkspacesCompanion.insert(
            id: workspaceId,
            userId: userId,
            name: 'Personal Workspace',
            workspaceType: const Value('personal'),
            isPersonal: const Value(true),
          ),
        );

    final demoProjectId = _uuid.v4();
    await db.into(db.localProjects).insertOnConflictUpdate(
          LocalProjectsCompanion.insert(
            id: demoProjectId,
            userId: userId,
            workspaceId: workspaceId,
            name: 'IEEE Trans. Research Pipeline [DEMO]',
            description: const Value(
              'Demonstration project combining manuscript prep, experiments, and review.',
            ),
            startDate: Value(now.subtract(const Duration(days: 7))),
            targetEndDate: Value(now.add(const Duration(days: 21))),
            progressPct: const Value(45),
          ),
        );

    final demoTasks = [
      (
        'Prepare lecture slides [DEMO]',
        'Teaching',
        'high',
        'in_progress',
        60,
        1
      ),
      (
        'Submit research manuscript [DEMO]',
        'Publications',
        'critical',
        'under_review',
        85,
        2
      ),
      (
        'Train deep learning model [DEMO]',
        'Research',
        'high',
        'in_progress',
        40,
        3
      ),
      (
        'Complete reviewer revisions [DEMO]',
        'Publications',
        'urgent',
        'pending',
        20,
        -1
      ),
      ('Attend faculty meeting [DEMO]', 'Meetings', 'medium', 'pending', 0, 0),
      (
        'Prepare research grant proposal [DEMO]',
        'Research',
        'high',
        'backlog',
        15,
        5
      ),
      (
        'Review student project [DEMO]',
        'Student Projects',
        'medium',
        'pending',
        50,
        2
      ),
      (
        'Schedule weekly work plan [DEMO]',
        'Personal',
        'low',
        'completed',
        100,
        -2
      ),
    ];

    for (var i = 0; i < demoTasks.length; i++) {
      final t = demoTasks[i];
      await db.into(db.localTasks).insert(
            LocalTasksCompanion.insert(
              id: _uuid.v4(),
              userId: userId,
              workspaceId: workspaceId,
              projectId: Value(demoProjectId),
              categoryName: Value(t.$2),
              title: t.$1,
              description: const Value(
                'Sample demonstration task. Use "Remove Demo Data" in Settings to clear.',
              ),
              priority: Value(t.$3),
              status: Value(t.$4),
              kanbanColumn: Value(t.$4 == 'completed'
                  ? 'Completed'
                  : t.$4 == 'in_progress'
                      ? 'In Progress'
                      : t.$4 == 'under_review'
                          ? 'Under Review'
                          : 'Pending'),
              sortOrder: Value(i.toDouble()),
              progressPct: Value(t.$5),
              startAt: Value(now.subtract(const Duration(days: 1))),
              dueAt: Value(now.add(Duration(days: t.$6))),
              estimatedMinutes: const Value(90),
              actualMinutes: Value(t.$4 == 'completed' ? 85 : 30),
              isDemo: const Value(true),
            ),
          );
    }

    await db.into(db.localCalendarEvents).insert(
          LocalCalendarEventsCompanion.insert(
            id: _uuid.v4(),
            userId: userId,
            workspaceId: workspaceId,
            title: 'Departmental Research Review [DEMO]',
            description: const Value('Weekly faculty & scholar progress sync'),
            location: const Value('Seminar Hall 2'),
            startAt: now.add(const Duration(hours: 2)),
            endAt: now.add(const Duration(hours: 3)),
          ),
        );

    await db.into(db.localNotes).insert(
          LocalNotesCompanion.insert(
            id: _uuid.v4(),
            userId: userId,
            workspaceId: workspaceId,
            title: 'Experiment Ablation Notes [DEMO]',
            content: const Value(
              '# Ablation Study\n- Baseline ResNet-50: 89.4% accuracy\n- Proposed Attention Fusion: 93.8% accuracy\n- Seed: 42',
            ),
            format: const Value('markdown'),
            isPinned: const Value(true),
            isDemo: const Value(true),
          ),
        );

    await db.into(db.localHabits).insert(
          LocalHabitsCompanion.insert(
            id: _uuid.v4(),
            userId: userId,
            workspaceId: workspaceId,
            title: 'Daily Research Writing (45 min) [DEMO]',
            currentStreak: const Value(6),
            longestStreak: const Value(14),
            completedDatesJson: Value(jsonEncode([
              now.toIso8601String().substring(0, 10),
            ])),
            isDemo: const Value(true),
          ),
        );

    await db.into(db.localGoals).insert(
          LocalGoalsCompanion.insert(
            id: _uuid.v4(),
            userId: userId,
            workspaceId: workspaceId,
            title: 'Publish 2 Q1 Journal Papers [DEMO]',
            horizon: const Value('annual'),
            targetValue: const Value(2),
            currentValue: const Value(1),
            targetDate: Value(now.add(const Duration(days: 180))),
            isDemo: const Value(true),
          ),
        );

    await db.into(db.localManuscripts).insert(
          LocalManuscriptsCompanion.insert(
            id: _uuid.v4(),
            userId: userId,
            workspaceId: workspaceId,
            title: 'Federated Attention Networks for Edge Diagnostics [DEMO]',
            researchArea: const Value('Deep Learning / Healthcare'),
            status: const Value('minor_revision'),
            proposedJournal:
                const Value('IEEE Transactions on Neural Networks'),
            publisher: const Value('IEEE'),
            quartile: const Value('Q1'),
            impactFactor: const Value(10.2),
            revisionDeadline: Value(now.add(const Duration(days: 12))),
            isDemo: const Value(true),
          ),
        );

    await db.into(db.localSubjects).insert(
          LocalSubjectsCompanion.insert(
            id: _uuid.v4(),
            userId: userId,
            workspaceId: workspaceId,
            code: 'CS-401',
            title: 'Machine Learning & Pattern Recognition [DEMO]',
            semester: const Value('Odd 2026'),
            classSection: const Value('B.Tech CSE - A'),
            syllabusCoveragePct: const Value(68),
            isDemo: const Value(true),
          ),
        );
  }

  static Future<void> removeDemoData({
    required AppDatabase db,
    required String userId,
  }) async {
    await (db.delete(db.localTasks)
          ..where((t) => t.userId.equals(userId) & t.isDemo.equals(true)))
        .go();
    await (db.delete(db.localNotes)
          ..where((t) => t.userId.equals(userId) & t.isDemo.equals(true)))
        .go();
    await (db.delete(db.localHabits)
          ..where((t) => t.userId.equals(userId) & t.isDemo.equals(true)))
        .go();
    await (db.delete(db.localGoals)
          ..where((t) => t.userId.equals(userId) & t.isDemo.equals(true)))
        .go();
    await (db.delete(db.localManuscripts)
          ..where((t) => t.userId.equals(userId) & t.isDemo.equals(true)))
        .go();
    await (db.delete(db.localSubjects)
          ..where((t) => t.userId.equals(userId) & t.isDemo.equals(true)))
        .go();
  }
}

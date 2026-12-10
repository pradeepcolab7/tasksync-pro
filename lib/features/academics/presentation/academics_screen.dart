import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../app/providers.dart';
import '../../../core/database/local_database.dart';

class AcademicsScreen extends ConsumerWidget {
  const AcademicsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    final userId = ref.watch(currentUserIdProvider);
    final wsId = ref.watch(activeWorkspaceIdProvider);

    return StreamBuilder<List<LocalSubject>>(
      stream: (db.select(db.localSubjects)
            ..where((s) => s.userId.equals(userId)))
          .watch(),
      builder: (context, snap) {
        final subjects = snap.data ?? const <LocalSubject>[];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Teaching & Academic Planner',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _addSubjectDialog(context, db, userId, wsId),
                  icon: const Icon(Icons.add),
                  label: const Text('Add Subject'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (subjects.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'No subjects configured. Manage semesters, syllabus coverage, lectures, lab schedules, and student projects.',
                  ),
                ),
              )
            else
              ...subjects.map(
                (s) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${s.code} — ${s.title}',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 15)),
                        const SizedBox(height: 4),
                        Text('${s.semester} • ${s.classSection}'),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: LinearProgressIndicator(
                                value: s.syllabusCoveragePct / 100.0,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text('${s.syllabusCoveragePct}% Syllabus'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _addSubjectDialog(
      BuildContext context, AppDatabase db, String userId, String wsId) async {
    final codeCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    final semCtrl = TextEditingController(text: 'Odd 2026');
    final secCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Academic Subject'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: codeCtrl,
                decoration: const InputDecoration(labelText: 'Subject Code')),
            const SizedBox(height: 8),
            TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Subject Title')),
            const SizedBox(height: 8),
            TextField(
                controller: semCtrl,
                decoration: const InputDecoration(labelText: 'Semester')),
            const SizedBox(height: 8),
            TextField(
                controller: secCtrl,
                decoration:
                    const InputDecoration(labelText: 'Class / Section')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty) return;
              await db.into(db.localSubjects).insert(
                    LocalSubjectsCompanion.insert(
                      id: const Uuid().v4(),
                      userId: userId,
                      workspaceId: wsId,
                      code: codeCtrl.text.trim().isEmpty
                          ? 'SUB-101'
                          : codeCtrl.text.trim(),
                      title: titleCtrl.text.trim(),
                      semester: Value(semCtrl.text.trim()),
                      classSection: Value(secCtrl.text.trim()),
                    ),
                  );
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

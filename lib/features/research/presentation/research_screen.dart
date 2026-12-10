import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../app/providers.dart';
import '../../../core/database/local_database.dart';

class ResearchScreen extends ConsumerWidget {
  const ResearchScreen({super.key});

  static const _statuses = [
    'research_idea',
    'literature_review',
    'dataset_collection',
    'methodology_development',
    'implementation',
    'experimental_evaluation',
    'manuscript_writing',
    'internal_review',
    'ready_for_submission',
    'submitted',
    'with_editor',
    'under_review',
    'minor_revision',
    'major_revision',
    'resubmitted',
    'accepted',
    'published',
    'rejected',
    'withdrawn',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    final userId = ref.watch(currentUserIdProvider);
    final wsId = ref.watch(activeWorkspaceIdProvider);

    return StreamBuilder<List<LocalManuscript>>(
      stream: (db.select(db.localManuscripts)
            ..where((m) => m.userId.equals(userId)))
          .watch(),
      builder: (context, snap) {
        final manuscripts = snap.data ?? const <LocalManuscript>[];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Research & Manuscript Pipeline',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () =>
                      _addManuscriptDialog(context, db, userId, wsId),
                  icon: const Icon(Icons.add),
                  label: const Text('Add Manuscript'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (manuscripts.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'No manuscripts yet. Track journal submissions, impact factors, quartiles, reviewer comments, datasets, and experiments.',
                  ),
                ),
              )
            else
              ...manuscripts.map(
                (m) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                m.title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                            ),
                            Chip(
                              label: Text(
                                m.status.replaceAll('_', ' ').toUpperCase(),
                                style: const TextStyle(fontSize: 10),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Journal: ${m.proposedJournal.isEmpty ? 'TBD' : m.proposedJournal}'
                          '${m.quartile.isNotEmpty ? ' • ${m.quartile}' : ''}'
                          '${m.impactFactor != null ? ' • IF ${m.impactFactor}' : ''}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButton<String>(
                                value: _statuses.contains(m.status)
                                    ? m.status
                                    : 'research_idea',
                                isDense: true,
                                items: _statuses
                                    .map((s) => DropdownMenuItem(
                                          value: s,
                                          child: Text(s.replaceAll('_', ' ')),
                                        ))
                                    .toList(),
                                onChanged: (next) async {
                                  if (next == null) return;
                                  await (db.update(db.localManuscripts)
                                        ..where((r) => r.id.equals(m.id)))
                                      .write(LocalManuscriptsCompanion(
                                          status: Value(next)));
                                },
                              ),
                            ),
                            IconButton(
                              tooltip: 'Delete Manuscript',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                await (db.delete(db.localManuscripts)
                                      ..where((r) => r.id.equals(m.id)))
                                    .go();
                              },
                            ),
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

  Future<void> _addManuscriptDialog(
      BuildContext context, AppDatabase db, String userId, String wsId) async {
    final titleCtrl = TextEditingController();
    final journalCtrl = TextEditingController();
    final areaCtrl = TextEditingController();
    String quartile = 'Q1';
    String? titleError;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('New Research Manuscript'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  labelText: 'Title',
                  errorText: titleError,
                ),
                onChanged: (_) {
                  if (titleError != null) setS(() => titleError = null);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                  controller: areaCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Research Area')),
              const SizedBox(height: 8),
              TextField(
                  controller: journalCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Proposed Journal')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: quartile,
                decoration: const InputDecoration(labelText: 'Quartile'),
                items: const ['Q1', 'Q2', 'Q3', 'Q4']
                    .map((q) => DropdownMenuItem(value: q, child: Text(q)))
                    .toList(),
                onChanged: (v) => setS(() => quartile = v ?? 'Q1'),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty) {
                  setS(() => titleError = 'Please enter a manuscript title');
                  return;
                }
                await db.into(db.localManuscripts).insert(
                      LocalManuscriptsCompanion.insert(
                        id: const Uuid().v4(),
                        userId: userId,
                        workspaceId: wsId,
                        title: titleCtrl.text.trim(),
                        researchArea: Value(areaCtrl.text.trim()),
                        proposedJournal: Value(journalCtrl.text.trim()),
                        quartile: Value(quartile),
                      ),
                    );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}

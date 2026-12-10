import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../app/providers.dart';
import '../../../core/database/local_database.dart';
import '../../../core/theme/app_theme.dart';

class NotesScreen extends ConsumerWidget {
  const NotesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    final userId = ref.watch(currentUserIdProvider);
    final wsId = ref.watch(activeWorkspaceIdProvider);

    return StreamBuilder<List<LocalNote>>(
      stream: (db.select(db.localNotes)
            ..where((n) => n.userId.equals(userId) & n.isDeleted.equals(false))
            ..orderBy([
              (n) => OrderingTerm.desc(n.isPinned),
              (n) => OrderingTerm.desc(n.updatedAt),
            ]))
          .watch(),
      builder: (context, snap) {
        final notes = snap.data ?? const <LocalNote>[];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Notes & Documents',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () =>
                      _noteDialog(context, db, userId, wsId),
                  icon: const Icon(Icons.note_add),
                  label: const Text('New Note'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (notes.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                      'No notes yet. Create Markdown notes, meeting minutes, research ideas, or checklists.'),
                ),
              )
            else
              ...notes.map(
                (n) => Card(
                  child: ListTile(
                    onTap: () => _noteDialog(context, db, userId, wsId,
                        existing: n),
                    leading: IconButton(
                      tooltip: n.isPinned ? 'Unpin Note' : 'Pin Note',
                      icon: Icon(
                        n.isPinned
                            ? Icons.push_pin
                            : Icons.description_outlined,
                        color: n.isPinned
                            ? AppTokens.darkAccent
                            : AppTokens.lightTextSecondary,
                      ),
                      onPressed: () async {
                        await (db.update(db.localNotes)
                              ..where((r) => r.id.equals(n.id)))
                            .write(LocalNotesCompanion(
                                isPinned: Value(!n.isPinned)));
                      },
                    ),
                    title: Text(n.title,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      n.content.isEmpty ? '[${n.format}]' : n.content,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Edit Note',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _noteDialog(
                              context, db, userId, wsId,
                              existing: n),
                        ),
                        IconButton(
                          tooltip: 'Delete Note',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            await (db.update(db.localNotes)
                                  ..where((r) => r.id.equals(n.id)))
                                .write(const LocalNotesCompanion(
                                    isDeleted: Value(true)));
                          },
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

  Future<void> _noteDialog(
    BuildContext context,
    AppDatabase db,
    String userId,
    String wsId, {
    LocalNote? existing,
  }) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final contentCtrl = TextEditingController(text: existing?.content ?? '');
    String format = existing?.format ?? 'markdown';
    String? titleError;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'Create Note' : 'Edit Note'),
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
              DropdownButtonFormField<String>(
                initialValue: format,
                decoration: const InputDecoration(labelText: 'Format'),
                items: const [
                  'markdown',
                  'plain',
                  'rich',
                  'checklist',
                  'meeting_minutes',
                  'research_idea',
                ]
                    .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                    .toList(),
                onChanged: (v) => setS(() => format = v ?? 'markdown'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: contentCtrl,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Content'),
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
                  setS(() => titleError = 'Please enter a note title');
                  return;
                }
                if (existing == null) {
                  await db.into(db.localNotes).insert(
                        LocalNotesCompanion.insert(
                          id: const Uuid().v4(),
                          userId: userId,
                          workspaceId: wsId,
                          title: titleCtrl.text.trim(),
                          content: Value(contentCtrl.text.trim()),
                          format: Value(format),
                        ),
                      );
                } else {
                  await (db.update(db.localNotes)
                        ..where((r) => r.id.equals(existing.id)))
                      .write(LocalNotesCompanion(
                    title: Value(titleCtrl.text.trim()),
                    content: Value(contentCtrl.text.trim()),
                    format: Value(format),
                    updatedAt: Value(DateTime.now().toUtc()),
                  ));
                }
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

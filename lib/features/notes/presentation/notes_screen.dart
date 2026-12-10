import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../app/providers.dart';
import '../../../core/database/local_database.dart';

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
                  onPressed: () => _addNoteDialog(context, db, userId, wsId),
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
                    leading: Icon(
                      n.isPinned ? Icons.push_pin : Icons.description_outlined,
                      color: const Color(0xFF0D9488),
                    ),
                    title: Text(n.title,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      n.content,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        await (db.update(db.localNotes)
                              ..where((r) => r.id.equals(n.id)))
                            .write(const LocalNotesCompanion(
                                isDeleted: Value(true)));
                      },
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _addNoteDialog(
      BuildContext context, AppDatabase db, String userId, String wsId) async {
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    String format = 'markdown';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Create Note'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: format,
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
                if (titleCtrl.text.trim().isEmpty) return;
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

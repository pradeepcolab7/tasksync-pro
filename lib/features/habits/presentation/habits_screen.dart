import 'dart:convert';
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../app/providers.dart';
import '../../../core/database/local_database.dart';

class HabitsScreen extends ConsumerWidget {
  const HabitsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    final userId = ref.watch(currentUserIdProvider);
    final wsId = ref.watch(activeWorkspaceIdProvider);
    final todayKey = DateTime.now().toIso8601String().substring(0, 10);

    return StreamBuilder<List<LocalHabit>>(
      stream: (db.select(db.localHabits)
            ..where((h) => h.userId.equals(userId) & h.isDeleted.equals(false)))
          .watch(),
      builder: (context, snap) {
        final habits = snap.data ?? const <LocalHabit>[];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Habit Tracker',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _addHabitDialog(context, db, userId, wsId),
                  icon: const Icon(Icons.add),
                  label: const Text('New Habit'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (habits.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                      'No habits tracked yet. Build daily, weekly, or custom streaks.'),
                ),
              )
            else
              ...habits.map((h) {
                final dates =
                    List<String>.from(jsonDecode(h.completedDatesJson) as List);
                final doneToday = dates.contains(todayKey);
                return Card(
                  child: ListTile(
                    leading: IconButton(
                      icon: Icon(
                        doneToday
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        color: doneToday ? Colors.green : Colors.grey,
                      ),
                      onPressed: () async {
                        if (doneToday) {
                          dates.remove(todayKey);
                        } else {
                          dates.add(todayKey);
                        }
                        final streak = doneToday
                            ? (h.currentStreak > 0 ? h.currentStreak - 1 : 0)
                            : h.currentStreak + 1;
                        await (db.update(db.localHabits)
                              ..where((r) => r.id.equals(h.id)))
                            .write(LocalHabitsCompanion(
                          completedDatesJson: Value(jsonEncode(dates)),
                          currentStreak: Value(streak),
                          longestStreak: Value(streak > h.longestStreak
                              ? streak
                              : h.longestStreak),
                        ));
                      },
                    ),
                    title: Text(h.title,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        '${h.frequency.toUpperCase()} • Streak: ${h.currentStreak}d (Best: ${h.longestStreak}d)'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: h.isPaused ? 'Resume' : 'Pause',
                          icon:
                              Icon(h.isPaused ? Icons.play_arrow : Icons.pause),
                          onPressed: () async {
                            await (db.update(db.localHabits)
                                  ..where((r) => r.id.equals(h.id)))
                                .write(LocalHabitsCompanion(
                                    isPaused: Value(!h.isPaused)));
                          },
                        ),
                        IconButton(
                          tooltip: 'Delete Habit',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            await (db.update(db.localHabits)
                                  ..where((r) => r.id.equals(h.id)))
                                .write(const LocalHabitsCompanion(
                                    isDeleted: Value(true)));
                          },
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }

  Future<void> _addHabitDialog(
      BuildContext context, AppDatabase db, String userId, String wsId) async {
    final titleCtrl = TextEditingController();
    String freq = 'daily';
    String? titleError;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Create Habit'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  labelText: 'Habit Name',
                  errorText: titleError,
                ),
                onChanged: (_) {
                  if (titleError != null) setS(() => titleError = null);
                },
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: freq,
                decoration: const InputDecoration(labelText: 'Frequency'),
                items: const ['daily', 'weekly', 'monthly', 'custom']
                    .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                    .toList(),
                onChanged: (v) => setS(() => freq = v ?? 'daily'),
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
                  setS(() => titleError = 'Please enter a habit name');
                  return;
                }
                await db.into(db.localHabits).insert(
                      LocalHabitsCompanion.insert(
                        id: const Uuid().v4(),
                        userId: userId,
                        workspaceId: wsId,
                        title: titleCtrl.text.trim(),
                        frequency: Value(freq),
                      ),
                    );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
  }
}

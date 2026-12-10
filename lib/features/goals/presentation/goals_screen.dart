import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../app/providers.dart';
import '../../../core/database/local_database.dart';

class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    final userId = ref.watch(currentUserIdProvider);
    final wsId = ref.watch(activeWorkspaceIdProvider);

    return StreamBuilder<List<LocalGoal>>(
      stream: (db.select(db.localGoals)
            ..where((g) => g.userId.equals(userId) & g.isDeleted.equals(false)))
          .watch(),
      builder: (context, snap) {
        final goals = snap.data ?? const <LocalGoal>[];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Goal Management',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _addGoalDialog(context, db, userId, wsId),
                  icon: const Icon(Icons.flag),
                  label: const Text('New Goal'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (goals.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                      'No goals yet. Set short-term, monthly, quarterly, annual, or long-term goals.'),
                ),
              )
            else
              ...goals.map((g) {
                final pct = g.targetValue > 0
                    ? (g.currentValue / g.targetValue).clamp(0.0, 1.0)
                    : 0.0;
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(g.title,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                            ),
                            Chip(label: Text(g.horizon.toUpperCase())),
                          ],
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(value: pct),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Text(
                                '${g.currentValue.toStringAsFixed(0)} / ${g.targetValue.toStringAsFixed(0)} (${(pct * 100).round()}%)'),
                            const Spacer(),
                            IconButton(
                              tooltip: 'Increment Progress',
                              icon: const Icon(Icons.add_circle_outline),
                              onPressed: () async {
                                final nextVal = (g.currentValue + 1)
                                    .clamp(0.0, g.targetValue);
                                await (db.update(db.localGoals)
                                      ..where((r) => r.id.equals(g.id)))
                                    .write(LocalGoalsCompanion(
                                  currentValue: Value(nextVal),
                                  status: Value(nextVal >= g.targetValue
                                      ? 'completed'
                                      : 'active'),
                                ));
                              },
                            ),
                            IconButton(
                              tooltip: 'Delete Goal',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                await (db.update(db.localGoals)
                                      ..where((r) => r.id.equals(g.id)))
                                    .write(const LocalGoalsCompanion(
                                  isDeleted: Value(true),
                                ));
                              },
                            ),
                          ],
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

  Future<void> _addGoalDialog(
      BuildContext context, AppDatabase db, String userId, String wsId) async {
    final titleCtrl = TextEditingController();
    final targetCtrl = TextEditingController(text: '100');
    String horizon = 'quarterly';
    String? titleError;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('New Goal'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  labelText: 'Goal Title',
                  errorText: titleError,
                ),
                onChanged: (_) {
                  if (titleError != null) setS(() => titleError = null);
                },
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: horizon,
                decoration: const InputDecoration(labelText: 'Horizon'),
                items: const [
                  'short_term',
                  'monthly',
                  'quarterly',
                  'annual',
                  'long_term'
                ]
                    .map((h) => DropdownMenuItem(value: h, child: Text(h)))
                    .toList(),
                onChanged: (v) => setS(() => horizon = v ?? 'quarterly'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: targetCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Target Value'),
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
                  setS(() => titleError = 'Please enter a goal title');
                  return;
                }
                await db.into(db.localGoals).insert(
                      LocalGoalsCompanion.insert(
                        id: const Uuid().v4(),
                        userId: userId,
                        workspaceId: wsId,
                        title: titleCtrl.text.trim(),
                        horizon: Value(horizon),
                        targetValue:
                            Value(double.tryParse(targetCtrl.text) ?? 100),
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

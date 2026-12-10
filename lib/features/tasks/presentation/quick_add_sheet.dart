import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../app/providers.dart';
import '../../../core/database/local_database.dart';
import '../../../core/services/ai_service.dart';
import '../../../core/services/demo_data_service.dart';
import '../../../core/services/notification_service.dart';

Future<void> showQuickAddTaskSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const QuickAddTaskSheet(),
  );
}

class QuickAddTaskSheet extends ConsumerStatefulWidget {
  const QuickAddTaskSheet({super.key});

  @override
  ConsumerState<QuickAddTaskSheet> createState() => _QuickAddTaskSheetState();
}

class _QuickAddTaskSheetState extends ConsumerState<QuickAddTaskSheet> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _priority = 'medium';
  String _category = 'Personal';
  DateTime? _dueAt = DateTime.now().add(const Duration(hours: 3));
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _applySmartParse() {
    if (_titleCtrl.text.trim().isEmpty) return;
    final parsed = AiAssistantService.parseDeterministic(_titleCtrl.text);
    setState(() {
      _priority = parsed.priority;
      _category = parsed.category;
      if (parsed.dueAt != null) _dueAt = parsed.dueAt;
    });
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    setState(() => _saving = true);

    final db = ref.read(databaseProvider);
    final userId = ref.read(currentUserIdProvider);
    final wsId = ref.read(activeWorkspaceIdProvider);
    final taskId = const Uuid().v4();

    try {
      await db.transaction(() async {
        await db.into(db.localTasks).insert(
              LocalTasksCompanion.insert(
                id: taskId,
                userId: userId,
                workspaceId: wsId,
                categoryName: Value(_category),
                title: title,
                description: Value(_descCtrl.text.trim()),
                priority: Value(_priority),
                dueAt: Value(_dueAt?.toUtc()),
              ),
            );

        await ref.read(syncServiceProvider).enqueueOperation(
          userId: userId,
          workspaceId: wsId,
          entityType: 'task',
          entityId: taskId,
          operation: 'create',
          baseVersion: 0,
          payload: {
            'id': taskId,
            'title': title,
            'description': _descCtrl.text.trim(),
            'priority': _priority,
            'status': 'pending',
            'due_at': _dueAt?.toUtc().toIso8601String(),
          },
        );
      });

      if (_dueAt != null) {
        try {
          await NotificationService.scheduleReminder(
            id: taskId.hashCode,
            title: 'Task Due: $title',
            body: 'Category: $_category • Priority: ${_priority.toUpperCase()}',
            scheduledAtUtc: _dueAt!.toUtc(),
          );
        } catch (_) {
          // The task is already stored. Reminders are best-effort on platforms
          // such as the web where persistent background alarms are limited.
        }
      }

      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save task: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Text(
                  'Quick Add Task',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _applySmartParse,
                  icon: const Icon(Icons.auto_fix_high, size: 18),
                  label: const Text('Smart Parse'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _titleCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Task Title (or natural language)',
                hintText: 'e.g., Revise manuscript tomorrow at 10 am urgent',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _priority,
                    decoration: const InputDecoration(labelText: 'Priority'),
                    items: const ['critical', 'urgent', 'high', 'medium', 'low']
                        .map((p) => DropdownMenuItem(
                              value: p,
                              child: Text(p.toUpperCase()),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => _priority = v ?? 'medium'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: DemoDataService.sampleCategories
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) =>
                        setState(() => _category = v ?? 'Personal'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text(_dueAt == null
                  ? 'No due date'
                  : 'Due: ${_dueAt!.toLocal().toString().substring(0, 16)}'),
              trailing: TextButton(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _dueAt ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (picked != null && context.mounted) {
                    final time = await showTimePicker(
                      context: context,
                      initialTime:
                          TimeOfDay.fromDateTime(_dueAt ?? DateTime.now()),
                    );
                    setState(() {
                      _dueAt = DateTime(
                        picked.year,
                        picked.month,
                        picked.day,
                        time?.hour ?? 10,
                        time?.minute ?? 0,
                      );
                    });
                  }
                },
                child: const Text('Pick Date & Time'),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check),
              label: Text(_saving ? 'Saving...' : 'Create Task'),
            ),
          ],
        ),
      ),
    );
  }
}

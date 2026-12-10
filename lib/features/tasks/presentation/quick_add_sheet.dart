import 'dart:convert';
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../app/providers.dart';
import '../../../core/database/local_database.dart';
import '../../../core/services/ai_service.dart';
import '../../../core/services/demo_data_service.dart';
import '../../../core/services/notification_service.dart';

Future<void> showQuickAddTaskSheet(
  BuildContext context, {
  LocalTask? existingTask,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => QuickAddTaskSheet(existingTask: existingTask),
  );
}

class QuickAddTaskSheet extends ConsumerStatefulWidget {
  const QuickAddTaskSheet({super.key, this.existingTask});
  final LocalTask? existingTask;

  @override
  ConsumerState<QuickAddTaskSheet> createState() => _QuickAddTaskSheetState();
}

class _QuickAddTaskSheetState extends ConsumerState<QuickAddTaskSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _estCtrl;
  final _subtaskCtrl = TextEditingController();

  late String _priority;
  late String _category;
  String? _projectId;
  DateTime? _dueAt;
  List<Map<String, dynamic>> _subtasks = [];
  String? _titleError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final t = widget.existingTask;
    _titleCtrl = TextEditingController(text: t?.title ?? '');
    _descCtrl = TextEditingController(text: t?.description ?? '');
    _estCtrl = TextEditingController(
      text: t?.estimatedMinutes != null ? '${t!.estimatedMinutes}' : '',
    );
    _priority = t?.priority ?? 'medium';
    _category = DemoDataService.sampleCategories.contains(t?.categoryName)
        ? t!.categoryName
        : 'Personal';
    _projectId = t?.projectId;
    _dueAt = t?.dueAt?.toLocal() ??
        (t == null ? DateTime.now().add(const Duration(hours: 3)) : null);
    if (t != null) {
      try {
        final raw = jsonDecode(t.subtasksJson) as List;
        _subtasks = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _estCtrl.dispose();
    _subtaskCtrl.dispose();
    super.dispose();
  }

  void _applySmartParse() {
    if (_titleCtrl.text.trim().isEmpty) {
      setState(() => _titleError = 'Enter a task title to parse');
      return;
    }
    final parsed = AiAssistantService.parseDeterministic(_titleCtrl.text);
    setState(() {
      _titleError = null;
      _priority = parsed.priority;
      _category = parsed.category;
      if (parsed.dueAt != null) _dueAt = parsed.dueAt;
    });
  }

  void _addSubtask() {
    final text = _subtaskCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _subtasks.add({'title': text, 'done': false});
      _subtaskCtrl.clear();
    });
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = 'Please enter a task title');
      return;
    }
    setState(() => _saving = true);

    final db = ref.read(databaseProvider);
    final userId = ref.read(currentUserIdProvider);
    final wsId = ref.read(activeWorkspaceIdProvider);
    final existing = widget.existingTask;
    final taskId = existing?.id ?? const Uuid().v4();
    final estMins = int.tryParse(_estCtrl.text.trim());
    final doneSubs = _subtasks.where((s) => s['done'] == true).length;
    final subPct = _subtasks.isNotEmpty
        ? (doneSubs / _subtasks.length * 100).round()
        : (existing?.progressPct ?? 0);

    try {
      await db.transaction(() async {
        if (existing == null) {
          await db.into(db.localTasks).insert(
                LocalTasksCompanion.insert(
                  id: taskId,
                  userId: userId,
                  workspaceId: wsId,
                  projectId: Value(_projectId),
                  categoryName: Value(_category),
                  title: title,
                  description: Value(_descCtrl.text.trim()),
                  priority: Value(_priority),
                  dueAt: Value(_dueAt?.toUtc()),
                  estimatedMinutes: Value(estMins),
                  subtasksJson: Value(jsonEncode(_subtasks)),
                  progressPct: Value(subPct),
                ),
              );
        } else {
          await (db.update(db.localTasks)..where((r) => r.id.equals(taskId)))
              .write(
            LocalTasksCompanion(
              projectId: Value(_projectId),
              categoryName: Value(_category),
              title: Value(title),
              description: Value(_descCtrl.text.trim()),
              priority: Value(_priority),
              dueAt: Value(_dueAt?.toUtc()),
              estimatedMinutes: Value(estMins),
              subtasksJson: Value(jsonEncode(_subtasks)),
              progressPct: Value(subPct),
              version: Value(existing.version + 1),
              updatedAt: Value(DateTime.now().toUtc()),
            ),
          );
        }

        await ref.read(syncServiceProvider).enqueueOperation(
          userId: userId,
          workspaceId: wsId,
          entityType: 'task',
          entityId: taskId,
          operation: existing == null ? 'create' : 'update',
          baseVersion: existing?.version ?? 0,
          payload: {
            'id': taskId,
            'title': title,
            'description': _descCtrl.text.trim(),
            'priority': _priority,
            'status': existing?.status ?? 'pending',
            'due_at': _dueAt?.toUtc().toIso8601String(),
          },
        );
      });

      if (_dueAt != null && existing == null) {
        try {
          await NotificationService.scheduleReminder(
            id: taskId.hashCode,
            title: 'Task Due: $title',
            body: 'Category: $_category • Priority: ${_priority.toUpperCase()}',
            scheduledAtUtc: _dueAt!.toUtc(),
          );
        } catch (_) {}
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
    final db = ref.watch(databaseProvider);
    final userId = ref.watch(currentUserIdProvider);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final isEdit = widget.existingTask != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  isEdit ? 'Edit Task' : 'Quick Add Task',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold),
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
              decoration: InputDecoration(
                labelText: 'Task Title (or natural language)',
                hintText: 'e.g., Revise manuscript tomorrow at 10 am urgent',
                errorText: _titleError,
              ),
              onChanged: (_) {
                if (_titleError != null) setState(() => _titleError = null);
              },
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
                    initialValue: _priority,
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
                    initialValue: _category,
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
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: StreamBuilder<List<LocalProject>>(
                    stream: (db.select(db.localProjects)
                          ..where((p) =>
                              p.userId.equals(userId) &
                              p.isDeleted.equals(false)))
                        .watch(),
                    builder: (_, snap) {
                      final projects = snap.data ?? const <LocalProject>[];
                      final validId =
                          projects.any((p) => p.id == _projectId)
                              ? _projectId
                              : null;
                      return DropdownButtonFormField<String?>(
                        initialValue: validId,
                        decoration:
                            const InputDecoration(labelText: 'Project'),
                        items: [
                          const DropdownMenuItem<String?>(
                              value: null, child: Text('No Project')),
                          ...projects.map((p) => DropdownMenuItem<String?>(
                                value: p.id,
                                child: Text(p.name,
                                    overflow: TextOverflow.ellipsis),
                              )),
                        ],
                        onChanged: (v) => setState(() => _projectId = v),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _estCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Est. min',
                      hintText: '30',
                    ),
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
            const Divider(),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _subtaskCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Add Subtask',
                      hintText: 'Optional checklist step',
                    ),
                    onSubmitted: (_) => _addSubtask(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Add Subtask',
                  onPressed: _addSubtask,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            if (_subtasks.isNotEmpty) ...[
              const SizedBox(height: 8),
              ...List.generate(_subtasks.length, (i) {
                final sub = _subtasks[i];
                final done = sub['done'] == true;
                return CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: done,
                  title: Text(sub['title']?.toString() ?? ''),
                  secondary: IconButton(
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () => setState(() => _subtasks.removeAt(i)),
                  ),
                  onChanged: (v) =>
                      setState(() => _subtasks[i]['done'] = v == true),
                );
              }),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check),
              label: Text(_saving
                  ? 'Saving...'
                  : (isEdit ? 'Save Changes' : 'Create Task')),
            ),
          ],
        ),
      ),
    );
  }
}

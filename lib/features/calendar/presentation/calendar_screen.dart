import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:uuid/uuid.dart';
import '../../../app/providers.dart';
import '../../../core/database/local_database.dart';
import '../../../core/services/export_service.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();
  CalendarFormat _format = CalendarFormat.month;
  String _viewMode = 'Calendar'; // Calendar | Agenda | Timeline

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final userId = ref.watch(currentUserIdProvider);
    final wsId = ref.watch(activeWorkspaceIdProvider);

    return StreamBuilder<List<LocalCalendarEvent>>(
      stream: (db.select(db.localCalendarEvents)
            ..where((e) => e.userId.equals(userId) & e.isDeleted.equals(false)))
          .watch(),
      builder: (context, snap) {
        final events = snap.data ?? const <LocalCalendarEvent>[];
        final dayEvents = events.where((e) {
          final l = e.startAt.toLocal();
          return l.year == _selectedDay.year &&
              l.month == _selectedDay.month &&
              l.day == _selectedDay.day;
        }).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'Calendar', label: Text('Calendar')),
                      ButtonSegment(value: 'Agenda', label: Text('Agenda')),
                      ButtonSegment(value: 'Timeline', label: Text('Timeline')),
                    ],
                    selected: {_viewMode},
                    onSelectionChanged: (s) =>
                        setState(() => _viewMode = s.first),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Export .ics',
                    icon: const Icon(Icons.file_download_outlined),
                    onPressed: () {
                      final ics = ExportService.exportEventsIcs(events);
                      showDialog<void>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('iCalendar (.ics) Export'),
                          content: SizedBox(
                            width: 480,
                            child: SingleChildScrollView(
                                child: SelectableText(ics)),
                          ),
                          actions: [
                            FilledButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              child: const Text('Close'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  FilledButton.icon(
                    onPressed: () =>
                        _showAddEventDialog(context, db, userId, wsId, events),
                    icon: const Icon(Icons.add),
                    label: const Text('Event'),
                  ),
                ],
              ),
            ),
            if (_viewMode == 'Calendar') ...[
              TableCalendar<LocalCalendarEvent>(
                firstDay: DateTime.utc(2020, 1, 1),
                lastDay: DateTime.utc(2035, 12, 31),
                focusedDay: _focusedDay,
                calendarFormat: _format,
                selectedDayPredicate: (d) => isSameDay(d, _selectedDay),
                onDaySelected: (sel, foc) => setState(() {
                  _selectedDay = sel;
                  _focusedDay = foc;
                }),
                onFormatChanged: (f) => setState(() => _format = f),
                eventLoader: (day) => events
                    .where((e) => isSameDay(e.startAt.toLocal(), day))
                    .toList(),
              ),
              const Divider(height: 1),
            ],
            Expanded(
              child: (_viewMode == 'Agenda' ? events : dayEvents).isEmpty
                  ? const Center(child: Text('No events scheduled'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount:
                          (_viewMode == 'Agenda' ? events : dayEvents).length,
                      itemBuilder: (ctx, i) {
                        final ev =
                            (_viewMode == 'Agenda' ? events : dayEvents)[i];
                        return Card(
                          child: ListTile(
                            leading: const Icon(Icons.event,
                                color: Color(0xFF0D9488)),
                            title: Text(ev.title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                            subtitle: Text(
                              '${ev.startAt.toLocal().toString().substring(0, 16)} → '
                              '${ev.endAt.toLocal().toString().substring(11, 16)} (${ev.eventTimezone})'
                              '${ev.location.isNotEmpty ? ' • ${ev.location}' : ''}',
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                await (db.update(db.localCalendarEvents)
                                      ..where((r) => r.id.equals(ev.id)))
                                    .write(const LocalCalendarEventsCompanion(
                                        isDeleted: Value(true)));
                              },
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showAddEventDialog(
    BuildContext context,
    AppDatabase db,
    String userId,
    String wsId,
    List<LocalCalendarEvent> existing,
  ) async {
    final titleCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    var start = DateTime(
        _selectedDay.year, _selectedDay.month, _selectedDay.day, 10, 0);
    var end = start.add(const Duration(hours: 1));

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Calendar Event (Asia/Kolkata)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Event Title'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: locCtrl,
              decoration: const InputDecoration(labelText: 'Location / Link'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final title = titleCtrl.text.trim();
              if (title.isEmpty) return;

              final hasConflict = existing.any((e) =>
                  start.isBefore(e.endAt.toLocal()) &&
                  end.isAfter(e.startAt.toLocal()));

              await db.into(db.localCalendarEvents).insert(
                    LocalCalendarEventsCompanion.insert(
                      id: const Uuid().v4(),
                      userId: userId,
                      workspaceId: wsId,
                      title: title,
                      location: Value(locCtrl.text.trim()),
                      startAt: start.toUtc(),
                      endAt: end.toUtc(),
                    ),
                  );
              if (ctx.mounted) {
                Navigator.of(ctx).pop();
                if (hasConflict) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                          'Warning: Overlapping event detected in this time slot.'),
                    ),
                  );
                }
              }
            },
            child: const Text('Save Event'),
          ),
        ],
      ),
    );
  }
}

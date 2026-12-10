import 'package:flutter_test/flutter_test.dart';
import 'package:tasksync_pro/core/database/local_database.dart';
import 'package:tasksync_pro/core/services/ai_service.dart';
import 'package:tasksync_pro/core/services/export_service.dart';
import 'package:tasksync_pro/core/services/sync_service.dart';

void main() {
  group('AiAssistantService deterministic parser', () {
    test('parses manuscript revision command with date, time, and reminder',
        () {
      final refDate = DateTime(2026, 12, 4, 9, 0); // Friday
      final parsed = AiAssistantService.parseDeterministic(
        'Create a task to revise my research manuscript next Friday at 10 AM and remind me one day before',
        now: refDate,
      );
      expect(parsed.usedAi, isFalse);
      expect(parsed.category, equals('Research'));
      expect(parsed.dueAt, isNotNull);
      expect(parsed.dueAt!.hour, equals(10));
      expect(parsed.reminderMinutesBefore, equals(1440));
    });

    test('extracts urgent priority and teaching category', () {
      final parsed = AiAssistantService.parseDeterministic(
        'Prepare lecture slides urgent tomorrow at 4:30 pm',
      );
      expect(parsed.priority, equals('urgent'));
      expect(parsed.category, equals('Teaching'));
      expect(parsed.dueAt?.hour, equals(16));
      expect(parsed.dueAt?.minute, equals(30));
    });
  });

  group('ExportService security & formatters', () {
    test('neutralizes spreadsheet formula injection in CSV/XLSX cells', () {
      expect(ExportService.sanitizeCell('=CMD("calc")'),
          equals("'=CMD(\"calc\")"));
      expect(ExportService.sanitizeCell('+1+1'), equals("'+1+1"));
      expect(ExportService.sanitizeCell('-2+3'), equals("'-2+3"));
      expect(ExportService.sanitizeCell('@SUM(A1:A2)'), equals("'@SUM(A1:A2)"));
      expect(ExportService.sanitizeCell('Normal Task'), equals('Normal Task'));
    });

    test('exports valid iCalendar VCALENDAR and VEVENT blocks', () {
      final now = DateTime.utc(2026, 12, 4, 10, 0);
      final event = LocalCalendarEvent(
        id: 'ev-1',
        userId: 'u-1',
        workspaceId: 'ws-1',
        title: 'Faculty Meeting',
        description: 'Agenda review',
        location: 'Room 101',
        colorHex: '#0D9488',
        startAt: now,
        endAt: now.add(const Duration(hours: 1)),
        eventTimezone: 'Asia/Kolkata',
        isAllDay: false,
        isPrivate: false,
        externalProvider: null,
        externalEventId: null,
        isDeleted: false,
        version: 1,
      );
      final ics = ExportService.exportEventsIcs([event]);
      expect(ics, contains('BEGIN:VCALENDAR'));
      expect(ics, contains('BEGIN:VEVENT'));
      expect(ics, contains('SUMMARY:Faculty Meeting'));
      expect(ics, contains('END:VCALENDAR'));
    });
  });

  group('SyncService backoff', () {
    test('computes bounded exponential backoff', () {
      expect(SyncService.backoffDuration(0).inSeconds, equals(1));
      expect(SyncService.backoffDuration(3).inSeconds, equals(8));
      expect(SyncService.backoffDuration(10).inSeconds, equals(300));
    });
  });
}

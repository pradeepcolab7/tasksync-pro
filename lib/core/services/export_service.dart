import 'dart:convert';
import 'dart:typed_data';
import 'package:csv/csv.dart';
import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../database/local_database.dart';

class ExportService {
  ExportService._();

  /// Protects CSV and XLSX cells against spreadsheet formula injection
  /// (OWASP CSV Injection prevention: prefixes =, +, -, @, \t, \r with ').
  static String sanitizeCell(String value) {
    if (value.isEmpty) return value;
    const triggers = ['=', '+', '-', '@', '\t', '\r'];
    if (triggers.any((t) => value.startsWith(t))) {
      return "'$value";
    }
    return value;
  }

  static String exportTasksCsv(List<LocalTask> tasks) {
    final rows = <List<dynamic>>[
      [
        'ID',
        'Title',
        'Category',
        'Priority',
        'Status',
        'Progress %',
        'Due Date (UTC)',
        'Estimated (min)',
        'Actual (min)',
      ],
      ...tasks.map((t) => [
            t.id,
            sanitizeCell(t.title),
            sanitizeCell(t.categoryName),
            t.priority,
            t.status,
            t.progressPct,
            t.dueAt?.toUtc().toIso8601String() ?? '',
            t.estimatedMinutes ?? '',
            t.actualMinutes,
          ]),
    ];
    return const ListToCsvConverter().convert(rows);
  }

  static String exportTasksJson(List<LocalTask> tasks) {
    final list = tasks
        .map((t) => {
              'id': t.id,
              'title': t.title,
              'description': t.description,
              'category': t.categoryName,
              'priority': t.priority,
              'status': t.status,
              'progress_pct': t.progressPct,
              'due_at': t.dueAt?.toUtc().toIso8601String(),
              'due_timezone': t.dueTimezone,
              'estimated_minutes': t.estimatedMinutes,
              'actual_minutes': t.actualMinutes,
              'version': t.version,
            })
        .toList();
    return const JsonEncoder.withIndent('  ').convert(list);
  }

  static Uint8List exportTasksXlsx(List<LocalTask> tasks) {
    final excel = Excel.createExcel();
    final sheet = excel['Tasks'];
    excel.delete('Sheet1');

    sheet.appendRow([
      TextCellValue('ID'),
      TextCellValue('Title'),
      TextCellValue('Category'),
      TextCellValue('Priority'),
      TextCellValue('Status'),
      TextCellValue('Progress %'),
      TextCellValue('Due Date (UTC)'),
      TextCellValue('Estimated Min'),
      TextCellValue('Actual Min'),
    ]);

    for (final t in tasks) {
      sheet.appendRow([
        TextCellValue(t.id),
        TextCellValue(sanitizeCell(t.title)),
        TextCellValue(sanitizeCell(t.categoryName)),
        TextCellValue(t.priority),
        TextCellValue(t.status),
        IntCellValue(t.progressPct),
        TextCellValue(t.dueAt?.toUtc().toIso8601String() ?? ''),
        IntCellValue(t.estimatedMinutes ?? 0),
        IntCellValue(t.actualMinutes),
      ]);
    }

    final encoded = excel.encode();
    return Uint8List.fromList(encoded ?? const []);
  }

  static Future<Uint8List> exportTasksPdf(
    List<LocalTask> tasks, {
    String reportTitle = 'TaskSync Pro — Productivity Report',
  }) async {
    final doc = pw.Document();
    final generatedAt = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Page ${ctx.pageNumber} of ${ctx.pagesCount} • Generated $generatedAt',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ),
        build: (ctx) => [
          pw.Header(
            level: 0,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  reportTitle,
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.blueGrey900,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Total Tasks: ${tasks.length} • Completed: ${tasks.where((t) => t.status == 'completed').length}',
                  style: const pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            headers: const ['Title', 'Category', 'Priority', 'Status', 'Due'],
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
              fontSize: 9,
            ),
            headerDecoration:
                const pw.BoxDecoration(color: PdfColors.blueGrey900),
            cellStyle: const pw.TextStyle(fontSize: 9),
            data: tasks
                .map((t) => [
                      t.title,
                      t.categoryName,
                      t.priority.toUpperCase(),
                      t.status.replaceAll('_', ' '),
                      t.dueAt != null
                          ? DateFormat('dd/MM/yy HH:mm')
                              .format(t.dueAt!.toLocal())
                          : '-',
                    ])
                .toList(),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static String exportEventsIcs(List<LocalCalendarEvent> events) {
    final buf = StringBuffer()
      ..writeln('BEGIN:VCALENDAR')
      ..writeln('VERSION:2.0')
      ..writeln('PRODID:-//TaskSync Pro//Productivity Manager//EN');

    String fmtUtc(DateTime dt) {
      final u = dt.toUtc();
      return '${u.year.toString().padLeft(4, '0')}'
          '${u.month.toString().padLeft(2, '0')}'
          '${u.day.toString().padLeft(2, '0')}T'
          '${u.hour.toString().padLeft(2, '0')}'
          '${u.minute.toString().padLeft(2, '0')}'
          '${u.second.toString().padLeft(2, '0')}Z';
    }

    for (final e in events.where((ev) => !ev.isDeleted)) {
      buf
        ..writeln('BEGIN:VEVENT')
        ..writeln('UID:${e.id}@tasksyncpro.app')
        ..writeln('DTSTAMP:${fmtUtc(DateTime.now())}')
        ..writeln('DTSTART:${fmtUtc(e.startAt)}')
        ..writeln('DTEND:${fmtUtc(e.endAt)}')
        ..writeln('SUMMARY:${e.title.replaceAll('\n', ' ')}')
        ..writeln('DESCRIPTION:${e.description.replaceAll('\n', '\\n')}')
        ..writeln('LOCATION:${e.location.replaceAll('\n', ' ')}')
        ..writeln('END:VEVENT');
    }

    buf.writeln('END:VCALENDAR');
    return buf.toString();
  }
}

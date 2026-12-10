import 'dart:convert';
import 'package:http/http.dart' as http;
import 'supabase_service.dart';

class ParsedTaskSuggestion {
  final String title;
  final String description;
  final String priority;
  final DateTime? dueAt;
  final int? reminderMinutesBefore;
  final String category;
  final List<String> subtasks;
  final bool usedAi;

  const ParsedTaskSuggestion({
    required this.title,
    this.description = '',
    this.priority = 'medium',
    this.dueAt,
    this.reminderMinutesBefore,
    this.category = 'Personal',
    this.subtasks = const [],
    this.usedAi = false,
  });
}

class AiAssistantService {
  /// Deterministic, offline, non-AI natural-language parser fallback.
  /// Always works even when AI is disabled or offline.
  static ParsedTaskSuggestion parseDeterministic(String input,
      {DateTime? now}) {
    final base = now ?? DateTime.now();
    final lower = input.toLowerCase();

    String priority = 'medium';
    if (lower.contains('critical') || lower.contains('highest')) {
      priority = 'critical';
    } else if (lower.contains('urgent') || lower.contains('asap')) {
      priority = 'urgent';
    } else if (lower.contains('high priority') ||
        lower.contains('important') ||
        RegExp(r'\bhigh\b').hasMatch(lower)) {
      priority = 'high';
    } else if (lower.contains('low priority') ||
        RegExp(r'\blow\b').hasMatch(lower)) {
      priority = 'low';
    }

    String category = 'Personal';
    if (lower.contains('manuscript') ||
        lower.contains('paper') ||
        lower.contains('research') ||
        lower.contains('dataset') ||
        lower.contains('experiment')) {
      category = 'Research';
    } else if (lower.contains('lecture') ||
        lower.contains('syllabus') ||
        lower.contains('exam') ||
        lower.contains('student')) {
      category = 'Teaching';
    } else if (lower.contains('meeting') || lower.contains('call')) {
      category = 'Meetings';
    }

    DateTime? dueDate;
    if (lower.contains('today')) {
      dueDate = DateTime(base.year, base.month, base.day, 18, 0);
    } else if (lower.contains('tomorrow')) {
      final t = base.add(const Duration(days: 1));
      dueDate = DateTime(t.year, t.month, t.day, 10, 0);
    } else if (lower.contains('next week')) {
      final t = base.add(const Duration(days: 7));
      dueDate = DateTime(t.year, t.month, t.day, 10, 0);
    } else if (lower.contains('next friday')) {
      final daysUntilFri = (DateTime.friday - base.weekday + 7) % 7 + 7;
      final t = base.add(Duration(days: daysUntilFri));
      dueDate = DateTime(t.year, t.month, t.day, 10, 0);
    }

    // Extract time like "at 10 am" or "at 4:30 pm"
    final timeMatch =
        RegExp(r'\b(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b', caseSensitive: false)
            .firstMatch(lower);
    if (timeMatch != null) {
      int hour = int.parse(timeMatch.group(1)!);
      final int minute = int.tryParse(timeMatch.group(2) ?? '0') ?? 0;
      final mer = timeMatch.group(3)!.toLowerCase();
      if (mer == 'pm' && hour < 12) hour += 12;
      if (mer == 'am' && hour == 12) hour = 0;
      final d = dueDate ?? base;
      dueDate = DateTime(d.year, d.month, d.day, hour, minute);
    }

    int? reminderMinutes;
    if (lower.contains('one day before') || lower.contains('1 day before')) {
      reminderMinutes = 1440;
    } else if (lower.contains('1 hour before') ||
        lower.contains('one hour before')) {
      reminderMinutes = 60;
    } else if (lower.contains('30 min') || lower.contains('half hour')) {
      reminderMinutes = 30;
    }

    return ParsedTaskSuggestion(
      title: input.trim(),
      priority: priority,
      dueAt: dueDate,
      reminderMinutesBefore: reminderMinutes,
      category: category,
      usedAi: false,
    );
  }

  /// Calls either Supabase AI Proxy (OpenAI/Gemini) or a local Ollama endpoint,
  /// falling back cleanly to [parseDeterministic] if disabled or unreachable.
  static Future<ParsedTaskSuggestion> parseWithOptionalAi({
    required String prompt,
    required bool aiEnabled,
    required String provider,
    String? ollamaEndpoint,
    String ollamaModel = 'llama3.2',
  }) async {
    if (!aiEnabled || provider == 'none') {
      return parseDeterministic(prompt);
    }

    if (provider == 'ollama' &&
        ollamaEndpoint != null &&
        ollamaEndpoint.isNotEmpty) {
      try {
        final res = await http
            .post(
              Uri.parse('$ollamaEndpoint/api/generate'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'model': ollamaModel,
                'stream': false,
                'format': 'json',
                'prompt':
                    'Extract JSON {title, priority, due_iso, category, subtasks} from: $prompt',
              }),
            )
            .timeout(const Duration(seconds: 12));
        if (res.statusCode == 200) {
          final body = jsonDecode(res.body) as Map<String, dynamic>;
          final parsed =
              jsonDecode(body['response'] as String) as Map<String, dynamic>;
          return ParsedTaskSuggestion(
            title: (parsed['title'] as String?) ?? prompt,
            priority: (parsed['priority'] as String?) ?? 'medium',
            dueAt: parsed['due_iso'] != null
                ? DateTime.tryParse(parsed['due_iso'] as String)
                : null,
            category: (parsed['category'] as String?) ?? 'Personal',
            subtasks: List<String>.from(parsed['subtasks'] ?? const []),
            usedAi: true,
          );
        }
      } catch (_) {
        return parseDeterministic(prompt);
      }
    }

    final client = SupabaseService.clientOrNull;
    if (client != null) {
      try {
        final res = await client.functions.invoke(
          'ai-assistant-proxy',
          body: {'prompt': prompt, 'provider': provider},
        );
        if (res.status == 200 && res.data != null) {
          final map = res.data is String
              ? jsonDecode(res.data as String) as Map<String, dynamic>
              : Map<String, dynamic>.from(res.data as Map);
          return ParsedTaskSuggestion(
            title: (map['title'] as String?) ?? prompt,
            description: (map['description'] as String?) ?? '',
            priority: (map['priority'] as String?) ?? 'medium',
            dueAt: map['due_iso'] != null
                ? DateTime.tryParse(map['due_iso'] as String)
                : null,
            reminderMinutesBefore: map['reminder_minutes_before'] as int?,
            category: (map['category'] as String?) ?? 'Personal',
            subtasks: List<String>.from(map['subtasks'] ?? const []),
            usedAi: true,
          );
        }
      } catch (_) {
        return parseDeterministic(prompt);
      }
    }

    return parseDeterministic(prompt);
  }
}

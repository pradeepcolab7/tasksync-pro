import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:uuid/uuid.dart';
import '../../../app/providers.dart';
import '../../../core/database/local_database.dart';
import '../../../core/services/ai_service.dart';

class AiAssistantScreen extends ConsumerStatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  ConsumerState<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends ConsumerState<AiAssistantScreen> {
  final _promptCtrl = TextEditingController();
  final SpeechToText _speech = SpeechToText();

  bool _aiEnabled = false;
  String _provider = 'none';
  String _voiceLocale = 'en_IN';
  bool _listening = false;
  ParsedTaskSuggestion? _preview;

  @override
  void dispose() {
    _promptCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleVoice() async {
    if (_listening) {
      await _speech.stop();
      setState(() => _listening = false);
      return;
    }
    final available = await _speech.initialize();
    if (!available) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Speech recognition unavailable on this device.')),
        );
      }
      return;
    }
    setState(() => _listening = true);
    await _speech.listen(
      localeId: _voiceLocale,
      onResult: (res) {
        setState(() {
          _promptCtrl.text = res.recognizedWords;
        });
      },
    );
  }

  Future<void> _analyze() async {
    if (_promptCtrl.text.trim().isEmpty) return;
    final suggestion = await AiAssistantService.parseWithOptionalAi(
      prompt: _promptCtrl.text.trim(),
      aiEnabled: _aiEnabled,
      provider: _provider,
    );
    if (mounted) setState(() => _preview = suggestion);
  }

  Future<void> _commitSuggestion() async {
    final s = _preview;
    if (s == null) return;
    final db = ref.read(databaseProvider);
    final userId = ref.read(currentUserIdProvider);
    final wsId = ref.read(activeWorkspaceIdProvider);

    await db.into(db.localTasks).insert(
          LocalTasksCompanion.insert(
            id: const Uuid().v4(),
            userId: userId,
            workspaceId: wsId,
            title: s.title,
            description: Value(s.description),
            priority: Value(s.priority),
            categoryName: Value(s.category),
            dueAt: Value(s.dueAt?.toUtc()),
          ),
        );
    setState(() {
      _preview = null;
      _promptCtrl.clear();
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Task created from Assistant preview')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'AI Personal Assistant & Voice',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Enable External/Local AI Provider'),
                  subtitle: const Text(
                      'When off, uses deterministic offline natural-language parsing.'),
                  value: _aiEnabled,
                  onChanged: (v) => setState(() => _aiEnabled = v),
                ),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _provider,
                        decoration:
                            const InputDecoration(labelText: 'AI Provider'),
                        items: const [
                          DropdownMenuItem(
                              value: 'none',
                              child: Text('Offline Deterministic')),
                          DropdownMenuItem(
                              value: 'gemini',
                              child: Text('Google Gemini (Proxy)')),
                          DropdownMenuItem(
                              value: 'openai', child: Text('OpenAI (Proxy)')),
                          DropdownMenuItem(
                              value: 'ollama', child: Text('Local Ollama')),
                        ],
                        onChanged: (v) =>
                            setState(() => _provider = v ?? 'none'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _voiceLocale,
                        decoration:
                            const InputDecoration(labelText: 'Voice Language'),
                        items: const [
                          DropdownMenuItem(
                              value: 'en_IN', child: Text('English (en-IN)')),
                          DropdownMenuItem(
                              value: 'hi_IN', child: Text('Hindi (hi-IN)')),
                        ],
                        onChanged: (v) =>
                            setState(() => _voiceLocale = v ?? 'en_IN'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _promptCtrl,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: 'Describe a task or speak',
            hintText:
                'e.g., Create a task to revise my research manuscript next Friday at 10 AM and remind me one day before.',
            suffixIcon: IconButton(
              tooltip: _listening ? 'Stop Listening' : 'Voice Input',
              icon: Icon(_listening ? Icons.mic : Icons.mic_none,
                  color: _listening ? Colors.red : null),
              onPressed: _toggleVoice,
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _analyze,
          icon: const Icon(Icons.auto_awesome),
          label: const Text('Parse & Preview Task'),
        ),
        if (_preview != null) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Preview (${_preview!.usedAi ? 'AI' : 'Deterministic'})',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  const Divider(),
                  Text('Title: ${_preview!.title}'),
                  Text('Category: ${_preview!.category}'),
                  Text('Priority: ${_preview!.priority.toUpperCase()}'),
                  Text('Due: ${_preview!.dueAt?.toLocal() ?? 'Not set'}'),
                  if (_preview!.reminderMinutesBefore != null)
                    Text(
                        'Reminder: ${_preview!.reminderMinutesBefore} minutes before'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _commitSuggestion,
                    icon: const Icon(Icons.check),
                    label: const Text('Confirm & Create Task'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

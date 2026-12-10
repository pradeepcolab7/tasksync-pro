import 'dart:async';
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../app/providers.dart';
import '../../../core/database/local_database.dart';
import '../../../core/services/notification_service.dart';

class FocusTimerScreen extends ConsumerStatefulWidget {
  const FocusTimerScreen({super.key});

  @override
  ConsumerState<FocusTimerScreen> createState() => _FocusTimerScreenState();
}

class _FocusTimerScreenState extends ConsumerState<FocusTimerScreen> {
  String _mode = 'focus'; // focus | short_break | long_break
  int _focusMinutes = 25;
  int _shortBreakMinutes = 5;
  int _longBreakMinutes = 15;
  int _completedFocusCount = 0;

  DateTime? _startedAt;
  int _accumulatedPausedSeconds = 0;
  bool _running = false;
  Timer? _ticker;

  int get _targetSeconds => switch (_mode) {
        'short_break' => _shortBreakMinutes * 60,
        'long_break' => _longBreakMinutes * 60,
        _ => _focusMinutes * 60,
      };

  int get _elapsedSeconds {
    if (_startedAt == null) return _accumulatedPausedSeconds;
    return _accumulatedPausedSeconds +
        DateTime.now().difference(_startedAt!).inSeconds;
  }

  int get _remainingSeconds =>
      (_targetSeconds - _elapsedSeconds).clamp(0, _targetSeconds);

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _start() {
    if (_running) return;
    setState(() {
      _startedAt = DateTime.now();
      _running = true;
    });
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remainingSeconds <= 0) {
        _completeSession();
      } else {
        setState(() {});
      }
    });
  }

  void _pause() {
    if (!_running) return;
    _ticker?.cancel();
    setState(() {
      _accumulatedPausedSeconds = _elapsedSeconds;
      _startedAt = null;
      _running = false;
    });
  }

  void _reset() {
    _ticker?.cancel();
    setState(() {
      _startedAt = null;
      _accumulatedPausedSeconds = 0;
      _running = false;
    });
  }

  Future<void> _completeSession() async {
    _ticker?.cancel();
    final elapsed = _elapsedSeconds;
    final db = ref.read(databaseProvider);
    final userId = ref.read(currentUserIdProvider);

    await db.into(db.localFocusSessions).insert(
          LocalFocusSessionsCompanion.insert(
            id: const Uuid().v4(),
            userId: userId,
            sessionType: Value(_mode),
            plannedSeconds: _targetSeconds,
            actualSeconds: Value(elapsed),
            startedAt:
                DateTime.now().subtract(Duration(seconds: elapsed)).toUtc(),
            endedAt: Value(DateTime.now().toUtc()),
            status: const Value('completed'),
          ),
        );

    await NotificationService.showImmediateNotification(
      id: DateTime.now().millisecondsSinceEpoch % 100000,
      title: 'Focus Session Complete',
      body: _mode == 'focus'
          ? 'Great work! Time for a break.'
          : 'Break finished. Ready to focus!',
    );

    setState(() {
      _running = false;
      _startedAt = null;
      _accumulatedPausedSeconds = 0;
      if (_mode == 'focus') {
        _completedFocusCount++;
        _mode = _completedFocusCount % 4 == 0 ? 'long_break' : 'short_break';
      } else {
        _mode = 'focus';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final rem = _remainingSeconds;
    final mins = (rem ~/ 60).toString().padLeft(2, '0');
    final secs = (rem % 60).toString().padLeft(2, '0');
    final progress = _targetSeconds > 0 ? 1.0 - (rem / _targetSeconds) : 0.0;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Pomodoro Focus Timer',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'focus', label: Text('Focus (25m)')),
            ButtonSegment(value: 'short_break', label: Text('Short (5m)')),
            ButtonSegment(value: 'long_break', label: Text('Long (15m)')),
          ],
          selected: {_mode},
          onSelectionChanged: (s) {
            _reset();
            setState(() => _mode = s.first);
          },
        ),
        const SizedBox(height: 28),
        Center(
          child: SizedBox(
            width: 220,
            height: 220,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  strokeWidth: 12,
                ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$mins:$secs',
                        style: const TextStyle(
                            fontSize: 44, fontWeight: FontWeight.bold),
                      ),
                      Text('Sessions: $_completedFocusCount'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: _running ? _pause : _start,
              icon: Icon(_running ? Icons.pause : Icons.play_arrow),
              label: Text(_running ? 'Pause' : 'Start'),
            ),
            const SizedBox(width: 12),
            OutlinedButton.icon(
              onPressed: _reset,
              icon: const Icon(Icons.refresh),
              label: const Text('Reset'),
            ),
            const SizedBox(width: 12),
            TextButton.icon(
              onPressed: _completeSession,
              icon: const Icon(Icons.skip_next),
              label: const Text('Complete'),
            ),
          ],
        ),
      ],
    );
  }
}

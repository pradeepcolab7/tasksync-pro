import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../config/app_config.dart';

class NotificationDiagnosticReport {
  final bool initialized;
  final bool permissionGranted;
  final String timezoneName;
  final int pendingCount;
  final String platformNote;

  const NotificationDiagnosticReport({
    required this.initialized,
    required this.permissionGranted,
    required this.timezoneName,
    required this.pendingCount,
    required this.platformNote,
  });
}

class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation(AppConfig.defaultTimezone));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }

    if (kIsWeb) {
      _initialized = true;
      return;
    }

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(initSettings);
    _initialized = true;
  }

  static Future<bool> requestPermissions() async {
    if (kIsWeb) return false;
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidImpl == null) return true;
    final granted = await androidImpl.requestNotificationsPermission();
    return granted ?? false;
  }

  static Future<void> showImmediateNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    await initialize();
    if (kIsWeb) return;

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'tasksync_reminders',
        'TaskSync Pro Reminders',
        channelDescription: 'Task deadlines, meetings, habits, and briefings',
        importance: Importance.high,
        priority: Priority.high,
        actions: <AndroidNotificationAction>[
          AndroidNotificationAction('mark_done', 'Complete'),
          AndroidNotificationAction('snooze_10', 'Snooze 10m'),
        ],
      ),
    );
    await _plugin.show(id, title, body, details);
  }

  static Future<void> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAtUtc,
  }) async {
    await initialize();
    if (kIsWeb) return;

    final scheduledTz = tz.TZDateTime.from(scheduledAtUtc.toUtc(), tz.local);
    if (scheduledTz.isBefore(tz.TZDateTime.now(tz.local))) return;

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'tasksync_reminders',
        'TaskSync Pro Reminders',
        channelDescription: 'Scheduled task and academic reminders',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    await _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduledTz,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  static Future<void> cancelReminder(int id) async {
    if (kIsWeb || !_initialized) return;
    await _plugin.cancel(id);
  }

  static Future<NotificationDiagnosticReport> runDiagnostics() async {
    await initialize();
    if (kIsWeb) {
      return NotificationDiagnosticReport(
        initialized: _initialized,
        permissionGranted: false,
        timezoneName: tz.local.name,
        pendingCount: 0,
        platformNote:
            'Web browsers do not support persistent background local alarms when closed; use Android APK or FCM push.',
      );
    }

    final pending = await _plugin.pendingNotificationRequests();
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final enabled = await androidImpl?.areNotificationsEnabled() ?? false;

    return NotificationDiagnosticReport(
      initialized: _initialized,
      permissionGranted: enabled,
      timezoneName: tz.local.name,
      pendingCount: pending.length,
      platformNote:
          'Android OEM battery optimization may defer inexact alarms during Doze mode. Disable battery optimization for TaskSync Pro for reliable delivery.',
    );
  }
}

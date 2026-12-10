import 'package:flutter/material.dart';
import '../../../core/services/notification_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  NotificationDiagnosticReport? _report;
  bool _morningBriefing = true;
  bool _eveningSummary = true;

  @override
  void initState() {
    super.initState();
    _refreshDiagnostics();
  }

  Future<void> _refreshDiagnostics() async {
    final rep = await NotificationService.runDiagnostics();
    if (mounted) setState(() => _report = rep);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Smart Reminders & Diagnostics',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Morning Briefing (08:00 IST)'),
                subtitle:
                    const Text('Daily summary of today tasks & deadlines'),
                value: _morningBriefing,
                onChanged: (v) => setState(() => _morningBriefing = v),
              ),
              SwitchListTile(
                title: const Text('Evening Pending Summary (20:00 IST)'),
                subtitle:
                    const Text('Review unfinished items before end of day'),
                value: _eveningSummary,
                onChanged: (v) => setState(() => _eveningSummary = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Notification Diagnostic Screen',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const Divider(),
                if (_report == null)
                  const CircularProgressIndicator()
                else ...[
                  Text('Initialized: ${_report!.initialized}'),
                  Text('Permission Granted: ${_report!.permissionGranted}'),
                  Text('Active Timezone: ${_report!.timezoneName}'),
                  Text('Pending Scheduled Alarms: ${_report!.pendingCount}'),
                  const SizedBox(height: 8),
                  Text(_report!.platformNote,
                      style: Theme.of(context).textTheme.bodySmall),
                ],
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: () async {
                        await NotificationService.requestPermissions();
                        await NotificationService.showImmediateNotification(
                          id: 9991,
                          title: 'TaskSync Pro Test Reminder',
                          body:
                              'Notifications are working! Snooze or mark done directly.',
                        );
                        await _refreshDiagnostics();
                      },
                      icon: const Icon(Icons.notifications_active),
                      label: const Text('Send Test Reminder'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _refreshDiagnostics,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Re-check'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/providers.dart';
import '../../../core/services/supabase_service.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _running = false;
  String _log =
      'Ready. Backups are encrypted with AES-256-GCM before upload to TaskSync-Pro-Data.';

  Future<void> _triggerBackup(String type) async {
    final client = SupabaseService.clientOrNull;
    if (client == null) {
      setState(() => _log =
          'Supabase backend is not configured yet. Use scripts/12_BACKUP_TO_GITHUB.bat or configure Edge Function secrets.');
      return;
    }
    setState(() {
      _running = true;
      _log = 'Running $type encrypted backup...';
    });
    try {
      final res = await client.functions.invoke(
        'github-encrypted-backup',
        body: {'backup_type': type},
      );
      ref.read(lastBackupTimestampProvider.notifier).state = DateTime.now();
      setState(() => _log = 'Backup result (${res.status}): ${res.data}');
    } catch (e) {
      setState(() => _log = 'Backup error: $e');
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lastBackup = ref.watch(lastBackupTimestampProvider);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Encrypted GitHub Backup & Restore',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Security Architecture',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                const Text(
                  '• Cipher: AES-256-GCM with unique 96-bit random IV per snapshot\n'
                  '• Destination: Private repository TaskSync-Pro-Data\n'
                  '• Auth: Server-side GitHub App (no PAT embedded in APK)\n'
                  '• Isolation: Normal workspace members cannot access system backups',
                ),
                const SizedBox(height: 12),
                Text(
                  lastBackup == null
                      ? 'Last Successful Backup: Not yet recorded in this session'
                      : 'Last Successful Backup: ${lastBackup.toLocal()}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed:
                          _running ? null : () => _triggerBackup('manual'),
                      icon: const Icon(Icons.backup),
                      label: const Text('Run Manual Backup'),
                    ),
                    OutlinedButton.icon(
                      onPressed:
                          _running ? null : () => _triggerBackup('daily'),
                      icon: const Icon(Icons.schedule),
                      label: const Text('Run Daily Snapshot'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SelectableText(_log),
          ),
        ),
      ],
    );
  }
}

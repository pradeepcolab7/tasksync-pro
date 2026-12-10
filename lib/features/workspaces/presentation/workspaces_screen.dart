import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../app/providers.dart';
import '../../../core/database/local_database.dart';
import '../../../core/services/supabase_service.dart';

class WorkspacesScreen extends ConsumerStatefulWidget {
  const WorkspacesScreen({super.key});

  @override
  ConsumerState<WorkspacesScreen> createState() => _WorkspacesScreenState();
}

class _WorkspacesScreenState extends ConsumerState<WorkspacesScreen> {
  static const _workspaceTypes = [
    'friends',
    'family',
    'academic_team',
    'research_lab',
    'student_project',
    'department',
    'custom',
  ];

  static const _roles = ['owner', 'admin', 'editor', 'member', 'viewer'];

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final userId = ref.watch(currentUserIdProvider);
    final activeWsId = ref.watch(activeWorkspaceIdProvider);

    return StreamBuilder<List<LocalWorkspace>>(
      stream: (db.select(db.localWorkspaces)
            ..where((w) => w.userId.equals(userId)))
          .watch(),
      builder: (context, snap) {
        final workspaces = snap.data ?? const <LocalWorkspace>[];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Workspaces & Collaboration',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _createWorkspaceDialog(context, db, userId),
                  icon: const Icon(Icons.group_add),
                  label: const Text('New Workspace'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                        'Role-Based Access Control (Enforced via PostgreSQL RLS)',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: _roles
                          .map((r) => Chip(label: Text(r.toUpperCase())))
                          .toList(),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (workspaces.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                      'Your Personal Workspace is active. Create a shared workspace to collaborate with friends, family, or research teams.'),
                ),
              )
            else
              ...workspaces.map(
                (w) => Card(
                  child: ListTile(
                    leading: Icon(
                      w.isPersonal ? Icons.person : Icons.groups,
                      color: const Color(0xFF0D9488),
                    ),
                    title: Text(w.name,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('Type: ${w.workspaceType}'),
                    trailing: Wrap(
                      spacing: 8,
                      children: [
                        if (activeWsId == w.id)
                          const Chip(label: Text('ACTIVE'))
                        else
                          OutlinedButton(
                            onPressed: () => ref
                                .read(activeWorkspaceIdProvider.notifier)
                                .state = w.id,
                            child: const Text('Switch'),
                          ),
                        if (!w.isPersonal)
                          IconButton(
                            tooltip: 'Invite Member',
                            icon: const Icon(Icons.link),
                            onPressed: () =>
                                _inviteDialog(context, w.id, w.name),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _createWorkspaceDialog(
      BuildContext context, AppDatabase db, String userId) async {
    final nameCtrl = TextEditingController();
    String wsType = 'research_lab';
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Create Shared Workspace'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Workspace Name'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: wsType,
                decoration: const InputDecoration(labelText: 'Workspace Type'),
                items: _workspaceTypes
                    .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                    .toList(),
                onChanged: (v) => setS(() => wsType = v ?? 'custom'),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final wsId = const Uuid().v4();
                await db.into(db.localWorkspaces).insert(
                      LocalWorkspacesCompanion.insert(
                        id: wsId,
                        userId: userId,
                        name: name,
                        workspaceType: Value(wsType),
                        isPersonal: const Value(false),
                      ),
                    );
                final client = SupabaseService.clientOrNull;
                if (client != null && SupabaseService.currentUserId != null) {
                  await client.from('workspaces').insert({
                    'id': wsId,
                    'owner_id': SupabaseService.currentUserId,
                    'name': name,
                    'workspace_type': wsType,
                    'is_personal': false,
                  });
                }
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _inviteDialog(
      BuildContext context, String workspaceId, String wsName) async {
    final emailCtrl = TextEditingController();
    String role = 'editor';
    final rawToken = base64UrlEncode(
        List<int>.generate(24, (_) => Random.secure().nextInt(256)));
    final tokenHash = sha256.convert(utf8.encode(rawToken)).toString();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Invite to $wsName'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: emailCtrl,
                decoration:
                    const InputDecoration(labelText: 'Collaborator Email'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: role,
                decoration: const InputDecoration(labelText: 'Role'),
                items: const ['admin', 'editor', 'member', 'viewer']
                    .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                    .toList(),
                onChanged: (v) => setS(() => role = v ?? 'member'),
              ),
              const SizedBox(height: 12),
              SelectableText(
                'Invite Token: $rawToken',
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Close')),
            FilledButton(
              onPressed: () async {
                final client = SupabaseService.clientOrNull;
                if (client != null && SupabaseService.currentUserId != null) {
                  await client.from('workspace_invitations').insert({
                    'workspace_id': workspaceId,
                    'invited_email': emailCtrl.text.trim(),
                    'role': role,
                    'token_hash': tokenHash,
                    'invited_by': SupabaseService.currentUserId,
                  });
                }
                if (ctx.mounted) {
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Invitation generated')),
                  );
                }
              },
              child: const Text('Send / Save Invite'),
            ),
          ],
        ),
      ),
    );
  }
}

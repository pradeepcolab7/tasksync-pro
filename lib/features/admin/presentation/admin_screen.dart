import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/providers.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/theme/app_theme.dart';

class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});

  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _stats = const {};
  List<Map<String, dynamic>> _users = const [];
  List<Map<String, dynamic>> _auditLogs = const [];
  String _search = '';

  @override
  void initState() {
    super.initState();
    _loadAdminData();
  }

  Future<void> _loadAdminData() async {
    final client = SupabaseService.clientOrNull;
    if (client == null) {
      setState(() {
        _loading = false;
        _error = 'Supabase backend is not configured.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final statsRes = await client.rpc('get_admin_platform_stats');
      final logsRes = await client
          .from('admin_audit_logs')
          .select()
          .order('created_at', ascending: false)
          .limit(25);

      List<Map<String, dynamic>> usersList = [];
      try {
        final fnRes = await client.functions.invoke(
          'admin-operations',
          body: {'action': 'list_users'},
        );
        if (fnRes.data is Map && fnRes.data['users'] is List) {
          usersList = List<Map<String, dynamic>>.from(
            (fnRes.data['users'] as List)
                .map((e) => Map<String, dynamic>.from(e as Map)),
          );
        }
      } catch (_) {
        // Edge Function may not be deployed yet; stats & audit logs still load.
      }

      if (mounted) {
        setState(() {
          _stats = Map<String, dynamic>.from(statsRes as Map);
          _auditLogs = List<Map<String, dynamic>>.from(
            (logsRes as List).map((e) => Map<String, dynamic>.from(e as Map)),
          );
          _users = usersList;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _runUserAction(String action, String targetUserId,
      {String? role}) async {
    final client = SupabaseService.clientOrNull;
    if (client == null) return;
    try {
      await client.functions.invoke(
        'admin-operations',
        body: {
          'action': action,
          'target_user_id': targetUserId,
          if (role != null) 'role': role,
        },
      );
      await _loadAdminData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Admin action failed: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(userRoleProvider);
    final isAdmin = role == 'super_admin' || role == 'admin';

    if (!isAdmin) {
      return const Center(
        child: Text('Forbidden: Administrator access required.'),
      );
    }

    final filteredUsers = _users.where((u) {
      if (_search.isEmpty) return true;
      final q = _search.toLowerCase();
      return (u['email']?.toString().toLowerCase().contains(q) ?? false) ||
          (u['full_name']?.toString().toLowerCase().contains(q) ?? false);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Administrator Control Panel',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  Text('Role: ${role.toUpperCase()} • Protected by RLS & Audit Logs',
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Refresh Admin Telemetry',
              onPressed: _loadAdminData,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_error != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Admin Telemetry Error: $_error',
                  style: const TextStyle(color: AppTokens.error)),
            ),
          )
        else ...[
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _statCard('Total Users', '${_stats['total_users'] ?? 0}',
                  AppTokens.primaryIndigo),
              _statCard('Verified Users', '${_stats['verified_users'] ?? 0}',
                  AppTokens.success),
              _statCard('Unverified', '${_stats['unverified_users'] ?? 0}',
                  AppTokens.warning),
              _statCard('Suspended', '${_stats['suspended_users'] ?? 0}',
                  AppTokens.error),
              _statCard('Active (7d)', '${_stats['active_users_7d'] ?? 0}',
                  AppTokens.darkAccent),
              _statCard('Total Tasks', '${_stats['total_tasks'] ?? 0}',
                  AppTokens.info),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('User Management',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                      const Spacer(),
                      SizedBox(
                        width: 240,
                        child: TextField(
                          decoration: const InputDecoration(
                            hintText: 'Search email or name...',
                            prefixIcon: Icon(Icons.search, size: 18),
                            isDense: true,
                          ),
                          onChanged: (v) => setState(() => _search = v.trim()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (filteredUsers.isEmpty)
                    const Text(
                      'No user list returned (deploy `admin-operations` Edge Function to manage users).',
                    )
                  else
                    ...filteredUsers.map((u) {
                      final uid = u['id']?.toString() ?? '';
                      final suspended = u['is_suspended'] == true;
                      final uRole = u['role']?.toString() ?? 'registered_user';
                      final verified = u['email_confirmed_at'] != null;
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: suspended
                              ? AppTokens.error
                              : AppTokens.primaryIndigo,
                          child: const Icon(Icons.person, color: Colors.white),
                        ),
                        title: Text(u['email']?.toString() ?? uid),
                        subtitle: Text(
                          '${u['full_name'] ?? ''} • Role: $uRole • ${verified ? 'Verified' : 'Unverified'}${suspended ? ' • SUSPENDED' : ''}',
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (act) {
                            if (act == 'suspend') {
                              _runUserAction('suspend_user', uid);
                            } else if (act == 'reactivate') {
                              _runUserAction('reactivate_user', uid);
                            } else if (act == 'make_admin') {
                              _runUserAction('change_role', uid, role: 'admin');
                            } else if (act == 'make_user') {
                              _runUserAction('change_role', uid,
                                  role: 'registered_user');
                            }
                          },
                          itemBuilder: (_) => [
                            if (!suspended)
                              const PopupMenuItem(
                                  value: 'suspend',
                                  child: Text('Suspend User'))
                            else
                              const PopupMenuItem(
                                  value: 'reactivate',
                                  child: Text('Reactivate User')),
                            if (role == 'super_admin') ...[
                              const PopupMenuItem(
                                  value: 'make_admin',
                                  child: Text('Grant Admin Role')),
                              const PopupMenuItem(
                                  value: 'make_user',
                                  child: Text('Set Registered User Role')),
                            ],
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Administrative Audit Logs',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 8),
                  if (_auditLogs.isEmpty)
                    const Text('No administrative actions logged yet.')
                  else
                    ..._auditLogs.map((log) => ListTile(
                          dense: true,
                          leading: const Icon(Icons.security, size: 18),
                          title: Text(log['action']?.toString() ?? ''),
                          subtitle: Text(
                              'Target: ${log['target_user_id'] ?? '-'} • ${log['created_at'] ?? ''}'),
                        )),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _statCard(String label, String value, Color color) {
    return SizedBox(
      width: 170,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value,
                  style: TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold, color: color)),
              const SizedBox(height: 4),
              Text(label, style: const TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

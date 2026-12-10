import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../app/providers.dart';
import '../../../core/config/app_config.dart';
import '../../../core/services/export_service.dart';
import '../../../core/services/supabase_service.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  bool _isRegister = false;
  bool _busy = false;
  String? _statusMsg;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final client = SupabaseService.clientOrNull;
    if (client == null) {
      setState(() => _statusMsg =
          'Supabase is not configured. Running in local offline mode.');
      return;
    }
    setState(() {
      _busy = true;
      _statusMsg = null;
    });
    try {
      if (_isRegister) {
        final res = await client.auth.signUp(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
          data: {'full_name': _nameCtrl.text.trim()},
        );
        if (res.user != null) {
          ref.read(currentUserIdProvider.notifier).state = res.user!.id;
        }
        _statusMsg = 'Registration submitted. Check email for verification.';
      } else {
        final res = await client.auth.signInWithPassword(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
        );
        if (res.user != null) {
          ref.read(currentUserIdProvider.notifier).state = res.user!.id;
        }
        _statusMsg = 'Signed in successfully.';
      }
    } on AuthException catch (e) {
      _statusMsg = e.message;
    } catch (e) {
      _statusMsg = e.toString();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = ref.watch(currentUserIdProvider);
    final client = SupabaseService.clientOrNull;
    final currentUser = client?.auth.currentUser;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Profile & Account Management',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: Text(currentUser?.email ?? 'Offline Local Account'),
            subtitle: Text(
                'Active Partition ID: $userId\nBackend: ${AppConfig.isSupabaseConfigured ? 'Connected' : 'Local Offline Mode'}'),
            trailing: currentUser != null
                ? OutlinedButton(
                    onPressed: () async {
                      await client?.auth.signOut();
                      ref.read(currentUserIdProvider.notifier).state =
                          'local-user-default';
                      setState(() {});
                    },
                    child: const Text('Sign Out'),
                  )
                : null,
          ),
        ),
        const SizedBox(height: 16),
        if (currentUser == null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _isRegister ? 'Create Independent Account' : 'Sign In',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  if (_isRegister) ...[
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(labelText: 'Full Name'),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _passwordCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Password'),
                  ),
                  const SizedBox(height: 12),
                  if (_statusMsg != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(_statusMsg!,
                          style: const TextStyle(color: Color(0xFF0D9488))),
                    ),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: Text(_isRegister ? 'Register' : 'Login'),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _isRegister = !_isRegister),
                    child: Text(_isRegister
                        ? 'Already have an account? Sign In'
                        : 'Need an account? Register'),
                  ),
                  const Divider(),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: client == null
                            ? null
                            : () => client.auth
                                .signInWithOAuth(OAuthProvider.google),
                        icon: const Icon(Icons.g_mobiledata),
                        label: const Text('Google Sign-In'),
                      ),
                      OutlinedButton.icon(
                        onPressed: client == null
                            ? null
                            : () => client.auth
                                .signInWithOAuth(OAuthProvider.github),
                        icon: const Icon(Icons.code),
                        label: const Text('GitHub Sign-In'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.download_for_offline),
            title: const Text('Export My Account Data (JSON)'),
            subtitle: const Text('Includes tasks owned by the active account'),
            trailing: OutlinedButton(
              onPressed: () async {
                final db = ref.read(databaseProvider);
                final tasks = await (db.select(db.localTasks)
                      ..where((t) => t.userId.equals(userId)))
                    .get();
                final jsonText = ExportService.exportTasksJson(tasks);
                if (context.mounted) {
                  showDialog<void>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Account Data Export'),
                      content: SizedBox(
                        width: 480,
                        child: SingleChildScrollView(
                            child: SelectableText(jsonText)),
                      ),
                      actions: [
                        FilledButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  );
                }
              },
              child: const Text('Export'),
            ),
          ),
        ),
      ],
    );
  }
}

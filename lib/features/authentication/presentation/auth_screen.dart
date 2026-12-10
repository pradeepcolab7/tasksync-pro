import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../app/providers.dart';
import '../../../core/config/app_config.dart';
import '../../../core/services/export_service.dart';
import '../../../core/services/migration_service.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/theme/app_theme.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.initialRegisterMode = false});
  final bool initialRegisterMode;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  late bool _isRegister;
  bool _obscurePass = true;
  bool _acceptedTerms = false;
  bool _busy = false;
  String? _statusMsg;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _isRegister = widget.initialRegisterMode;
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  ({String label, double score, Color color}) _passwordStrength(String p) {
    if (p.isEmpty) return (label: '', score: 0, color: Colors.grey);
    int pts = 0;
    if (p.length >= 8) pts++;
    if (p.length >= 12) pts++;
    if (RegExp(r'[A-Z]').hasMatch(p) && RegExp(r'[a-z]').hasMatch(p)) pts++;
    if (RegExp(r'\d').hasMatch(p)) pts++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(p)) pts++;
    if (pts <= 2) return (label: 'Weak', score: 0.33, color: AppTokens.error);
    if (pts <= 3) return (label: 'Fair', score: 0.66, color: AppTokens.warning);
    return (label: 'Strong', score: 1.0, color: AppTokens.success);
  }

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim();
    final pass = _passwordCtrl.text;

    if (!email.contains('@') || !email.contains('.')) {
      setState(() {
        _isError = true;
        _statusMsg = 'Please enter a valid email address.';
      });
      return;
    }

    if (_isRegister) {
      if (_nameCtrl.text.trim().isEmpty) {
        setState(() {
          _isError = true;
          _statusMsg = 'Please enter your full name.';
        });
        return;
      }
      if (pass.length < 8) {
        setState(() {
          _isError = true;
          _statusMsg = 'Password must be at least 8 characters.';
        });
        return;
      }
      if (pass != _confirmCtrl.text) {
        setState(() {
          _isError = true;
          _statusMsg = 'Passwords do not match.';
        });
        return;
      }
      if (!_acceptedTerms) {
        setState(() {
          _isError = true;
          _statusMsg = 'Please accept the Terms of Service and Privacy Policy.';
        });
        return;
      }
    }

    final client = SupabaseService.clientOrNull;
    if (client == null) {
      setState(() {
        _isError = true;
        _statusMsg =
            'Supabase is not configured. Running in local offline mode.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _statusMsg = null;
      _isError = false;
    });

    try {
      if (_isRegister) {
        final res = await client.auth.signUp(
          email: email,
          password: pass,
          data: {'full_name': _nameCtrl.text.trim()},
        );
        if (res.session != null && res.user != null) {
          await _onSignedIn(res.user!);
        } else if (mounted) {
          context.go('/verify-email?email=${Uri.encodeComponent(email)}');
        }
      } else {
        final res = await client.auth.signInWithPassword(
          email: email,
          password: pass,
        );
        if (res.user != null) {
          if (res.user!.emailConfirmedAt == null) {
            if (mounted) {
              context.go('/verify-email?email=${Uri.encodeComponent(email)}');
            }
            return;
          }
          await _onSignedIn(res.user!);
        }
      }
    } on AuthException catch (e) {
      if (e.message.toLowerCase().contains('email not confirmed') && mounted) {
        context.go('/verify-email?email=${Uri.encodeComponent(email)}');
        return;
      }
      setState(() {
        _isError = true;
        _statusMsg = e.message;
      });
    } catch (e) {
      setState(() {
        _isError = true;
        _statusMsg = e.toString();
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendOtpLogin() async {
    final email = _emailCtrl.text.trim();
    if (!email.contains('@')) {
      setState(() {
        _isError = true;
        _statusMsg = 'Enter your registered email address for OTP login.';
      });
      return;
    }
    final client = SupabaseService.clientOrNull;
    if (client == null) return;
    setState(() {
      _busy = true;
      _statusMsg = null;
      _isError = false;
    });
    try {
      await client.auth.signInWithOtp(
        email: email,
        shouldCreateUser: false,
      );
      if (mounted) {
        context.go(
            '/verify-email?email=${Uri.encodeComponent(email)}&otpLogin=true');
      }
    } on AuthException catch (e) {
      setState(() {
        _isError = true;
        _statusMsg = e.message;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onSignedIn(User user) async {
    final role = await SupabaseService.fetchUserRole(user.id);
    if (role == 'suspended') {
      await SupabaseService.clientOrNull?.auth.signOut();
      setState(() {
        _isError = true;
        _statusMsg =
            'Your account is suspended. Contact an administrator for assistance.';
      });
      return;
    }

    ref.read(currentUserIdProvider.notifier).state = user.id;
    ref.read(userRoleProvider.notifier).state = role;

    final db = ref.read(databaseProvider);
    final preview = await MigrationService.previewLocalDefault(db);
    if (preview.total > 0 && mounted) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Migrate Local Browser Data?'),
          content: Text(
            'Found ${preview.total} existing local records '
            '(${preview.tasks} tasks, ${preview.notes} notes, '
            '${preview.goals} goals, ${preview.habits} habits) in local-user-default.\n\n'
            'Copy them into your private account (${user.email})? '
            'Your original local backup will remain preserved.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Keep Separate'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Migrate to My Account'),
            ),
          ],
        ),
      );
      if (confirm == true) {
        await MigrationService.copyLocalDefaultToUser(
          db: db,
          targetUserId: user.id,
          targetWorkspaceId: ref.read(activeWorkspaceIdProvider),
        );
      }
    }

    if (mounted) context.go('/dashboard');
  }

  Future<void> _signOut() async {
    await SupabaseService.clientOrNull?.auth.signOut();
    ref.read(currentUserIdProvider.notifier).state = 'local-user-default';
    ref.read(userRoleProvider.notifier).state = 'registered_user';
    ref.read(globalSearchQueryProvider.notifier).state = '';
    if (mounted) context.go('/landing');
  }

  @override
  Widget build(BuildContext context) {
    final userId = ref.watch(currentUserIdProvider);
    final role = ref.watch(userRoleProvider);
    final client = SupabaseService.clientOrNull;
    final currentUser = client?.auth.currentUser;
    final width = MediaQuery.sizeOf(context).width;

    if (currentUser != null) {
      return _buildSignedInProfile(context, currentUser, userId, role);
    }

    final formCard = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _isRegister ? 'Create Free Account' : 'Sign In',
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.bold),
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.go('/landing'),
                      child: const Text('Home'),
                    ),
                  ],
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
                  decoration: const InputDecoration(labelText: 'Email Address'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _passwordCtrl,
                  obscureText: _obscurePass,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    suffixIcon: IconButton(
                      icon: Icon(_obscurePass
                          ? Icons.visibility
                          : Icons.visibility_off),
                      onPressed: () =>
                          setState(() => _obscurePass = !_obscurePass),
                    ),
                  ),
                ),
                if (_isRegister) ...[
                  const SizedBox(height: 8),
                  Builder(builder: (_) {
                    final s = _passwordStrength(_passwordCtrl.text);
                    if (s.label.isEmpty) return const SizedBox.shrink();
                    return Row(
                      children: [
                        Expanded(
                          child: LinearProgressIndicator(
                            value: s.score,
                            color: s.color,
                            minHeight: 5,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(s.label,
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: s.color)),
                      ],
                    );
                  }),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _confirmCtrl,
                    obscureText: _obscurePass,
                    decoration:
                        const InputDecoration(labelText: 'Confirm Password'),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _acceptedTerms,
                    onChanged: (v) =>
                        setState(() => _acceptedTerms = v == true),
                    title: const Text(
                      'I accept the Terms of Service & Privacy Policy',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
                if (!_isRegister)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => context.go('/forgot-password'),
                      child: const Text('Forgot Password?'),
                    ),
                  ),
                const SizedBox(height: 8),
                if (_statusMsg != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      _statusMsg!,
                      style: TextStyle(
                        color:
                            _isError ? AppTokens.error : AppTokens.darkAccent,
                        fontSize: 13,
                      ),
                    ),
                  ),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTokens.darkAccent,
                    foregroundColor: const Color(0xFF06201E),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(
                    _busy
                        ? 'Please wait...'
                        : (_isRegister ? 'Create Account' : 'Sign In'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (!_isRegister) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _sendOtpLogin,
                    icon: const Icon(Icons.pin_outlined, size: 18),
                    label: const Text('Sign In with Email OTP'),
                  ),
                ],
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => setState(() {
                    _isRegister = !_isRegister;
                    _statusMsg = null;
                  }),
                  child: Text(_isRegister
                      ? 'Already have an account? Sign In'
                      : 'Need an account? Create Free Account'),
                ),
                const Divider(),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: AppConfig.isSupabaseConfigured
                          ? () => client?.auth.signInWithOAuth(
                              OAuthProvider.google,
                              redirectTo: Uri.base.origin)
                          : null,
                      icon: const Icon(Icons.g_mobiledata),
                      label: const Text('Google Sign-In'),
                    ),
                    OutlinedButton.icon(
                      onPressed: AppConfig.isSupabaseConfigured
                          ? () => client?.auth.signInWithOAuth(
                              OAuthProvider.github,
                              redirectTo: Uri.base.origin)
                          : null,
                      icon: const Icon(Icons.code),
                      label: const Text('GitHub Sign-In'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (width >= 960) {
      return Scaffold(
        body: Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(48),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF0A0E1A), Color(0xFF1E1B4B)],
                  ),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.bolt_rounded,
                        color: AppTokens.darkAccent, size: 48),
                    SizedBox(height: 16),
                    Text(
                      'TaskSync Pro',
                      style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: Colors.white),
                    ),
                    SizedBox(height: 10),
                    Text(
                      'Organize smarter. Focus better. Achieve more.',
                      style: TextStyle(fontSize: 18, color: Colors.white70),
                    ),
                    SizedBox(height: 24),
                    Text(
                      '• Private multi-user workspaces protected by Row Level Security\n'
                      '• Email OTP verification & TOTP multi-factor authentication\n'
                      '• Tasks, Subtasks, Projects, Kanban, Gantt, Focus & Research',
                      style: TextStyle(
                          fontSize: 14, color: Colors.white60, height: 1.6),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(child: Center(child: Padding(padding: const EdgeInsets.all(24), child: formCard))),
          ],
        ),
      );
    }

    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: formCard,
        ),
      ),
    );
  }

  Widget _buildSignedInProfile(
      BuildContext context, User user, String userId, String role) {
    final verified = user.emailConfirmedAt != null;
    final isAdmin = role == 'super_admin' || role == 'admin';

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
            title: Text(user.email ?? userId),
            subtitle: Text(
              'Role: ${role.toUpperCase()} • ${verified ? 'Email Verified' : 'Unverified'}\n'
              'Partition ID: $userId',
            ),
            trailing: OutlinedButton(
              onPressed: _signOut,
              child: const Text('Sign Out'),
            ),
          ),
        ),
        if (isAdmin) ...[
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.admin_panel_settings,
                  color: AppTokens.darkAccent),
              title: const Text('Administrator Control Panel'),
              subtitle: const Text(
                  'View platform metrics, manage users, and inspect audit logs.'),
              trailing: FilledButton(
                onPressed: () => context.go('/admin'),
                child: const Text('Open Admin'),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.security, color: AppTokens.primaryIndigo),
            title: const Text('Two-Factor Authentication (TOTP MFA)'),
            subtitle: const Text(
                'Enroll an authenticator app for Super Admin / account security.'),
            trailing: OutlinedButton(
              onPressed: () async {
                final client = SupabaseService.clientOrNull;
                if (client == null) return;
                try {
                  final enroll = await client.auth.mfa
                      .enroll(factorType: FactorType.totp);
                  if (!context.mounted) return;
                  showDialog<void>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('TOTP MFA Enrollment'),
                      content: SelectableText(
                        'Scan or enter this TOTP secret in Google Authenticator / Authy:\n\n'
                        'Secret: ${enroll.totp?.secret ?? 'N/A'}\n'
                        'URI: ${enroll.totp?.uri ?? 'N/A'}',
                      ),
                      actions: [
                        FilledButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Done'),
                        ),
                      ],
                    ),
                  );
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('MFA enroll error: $e')));
                  }
                }
              },
              child: const Text('Setup MFA'),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.file_download_outlined),
            title: const Text('Export My Account Data (JSON)'),
            subtitle: const Text(
                'Includes only records belonging to the active user account.'),
            trailing: OutlinedButton(
              onPressed: () async {
                final db = ref.read(databaseProvider);
                final tasks = await (db.select(db.localTasks)
                      ..where((t) => t.userId.equals(userId)))
                    .get();
                final jsonStr = ExportService.exportTasksJson(tasks);
                if (!context.mounted) return;
                showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text('Account Export ($userId)'),
                    content: SizedBox(
                      width: 480,
                      child:
                          SingleChildScrollView(child: SelectableText(jsonStr)),
                    ),
                    actions: [
                      FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                );
              },
              child: const Text('Export'),
            ),
          ),
        ),
      ],
    );
  }
}

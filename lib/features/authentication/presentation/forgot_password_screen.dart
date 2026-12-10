import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/theme/app_theme.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _stepTwo = false;
  bool _busy = false;
  bool _obscure = true;
  String? _statusMsg;
  bool _isError = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendReset() async {
    final email = _emailCtrl.text.trim();
    if (!email.contains('@')) {
      setState(() {
        _isError = true;
        _statusMsg = 'Please enter a valid email address.';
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
      await client.auth.resetPasswordForEmail(email);
      setState(() {
        _stepTwo = true;
        _statusMsg = 'If an account exists for $email, a recovery code/link has been sent.';
      });
    } on AuthException catch (e) {
      setState(() {
        _isError = true;
        _statusMsg = e.message;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmReset() async {
    final code = _otpCtrl.text.trim();
    final pass = _passCtrl.text;
    if (code.length != 6) {
      setState(() {
        _isError = true;
        _statusMsg = 'Enter the 6-digit recovery code.';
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
    final client = SupabaseService.clientOrNull;
    if (client == null) return;

    setState(() {
      _busy = true;
      _statusMsg = null;
      _isError = false;
    });
    try {
      await client.auth.verifyOTP(
        email: _emailCtrl.text.trim(),
        token: code,
        type: OtpType.recovery,
      );
      await client.auth.updateUser(UserAttributes(password: pass));
      await client.auth.signOut();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password updated. Please sign in.')),
        );
        context.go('/auth');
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Password Recovery',
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _stepTwo
                          ? 'Enter the recovery code from your email and choose a new password.'
                          : 'Enter your registered email address to receive a recovery code.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _emailCtrl,
                      enabled: !_stepTwo,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Email Address'),
                    ),
                    if (_stepTwo) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _otpCtrl,
                        maxLength: 6,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(
                          labelText: '6-Digit Recovery Code',
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _passCtrl,
                        obscureText: _obscure,
                        decoration: InputDecoration(
                          labelText: 'New Password (min 8 chars)',
                          suffixIcon: IconButton(
                            icon: Icon(_obscure
                                ? Icons.visibility
                                : Icons.visibility_off),
                            onPressed: () => setState(() => _obscure = !_obscure),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _confirmCtrl,
                        obscureText: _obscure,
                        decoration: const InputDecoration(
                            labelText: 'Confirm New Password'),
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (_statusMsg != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          _statusMsg!,
                          style: TextStyle(
                            color: _isError ? AppTokens.error : AppTokens.success,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    FilledButton(
                      onPressed:
                          _busy ? null : (_stepTwo ? _confirmReset : _sendReset),
                      child: Text(_busy
                          ? 'Please wait...'
                          : (_stepTwo ? 'Update Password' : 'Send Recovery Code')),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => context.go('/auth'),
                      child: const Text('Back to Sign In'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

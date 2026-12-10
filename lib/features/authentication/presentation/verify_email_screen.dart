import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../app/providers.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/theme/app_theme.dart';

class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key, this.initialEmail = '', this.isOtpLogin = false});
  final String initialEmail;
  final bool isOtpLogin;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  final _otpCtrl = TextEditingController();
  bool _busy = false;
  int _cooldownSeconds = 60;
  Timer? _timer;
  String? _statusMsg;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otpCtrl.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldownSeconds = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_cooldownSeconds <= 1) {
        t.cancel();
        setState(() => _cooldownSeconds = 0);
      } else {
        setState(() => _cooldownSeconds--);
      }
    });
  }

  String _maskEmail(String email) {
    final parts = email.split('@');
    if (parts.length != 2 || parts[0].isEmpty) return email;
    final name = parts[0];
    final prefix = name.length <= 2 ? name[0] : name.substring(0, 2);
    return '$prefix***@${parts[1]}';
  }

  Future<void> _verifyOtp() async {
    final code = _otpCtrl.text.trim();
    if (code.length != 6) {
      setState(() {
        _isError = true;
        _statusMsg = 'Enter the 6-digit verification code from your email.';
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
      AuthResponse res;
      if (widget.isOtpLogin) {
        res = await client.auth.verifyOTP(
          email: widget.initialEmail,
          token: code,
          type: OtpType.email,
        );
      } else {
        res = await client.auth.verifyOTP(
          email: widget.initialEmail,
          token: code,
          type: OtpType.signup,
        );
      }
      if (res.user != null) {
        ref.read(currentUserIdProvider.notifier).state = res.user!.id;
        final role = await SupabaseService.fetchUserRole(res.user!.id);
        ref.read(userRoleProvider.notifier).state = role;
        if (mounted) context.go('/dashboard');
      }
    } on AuthException catch (e) {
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

  Future<void> _resendOtp() async {
    if (_cooldownSeconds > 0) return;
    final client = SupabaseService.clientOrNull;
    if (client == null) return;

    setState(() {
      _busy = true;
      _statusMsg = null;
      _isError = false;
    });
    try {
      if (widget.isOtpLogin) {
        await client.auth.signInWithOtp(
          email: widget.initialEmail,
          shouldCreateUser: false,
        );
      } else {
        await client.auth.resend(
          type: OtpType.signup,
          email: widget.initialEmail,
        );
      }
      _startCooldown();
      setState(() {
        _isError = false;
        _statusMsg = 'A new verification code has been sent.';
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
                    const Icon(Icons.mark_email_read_outlined,
                        size: 48, color: AppTokens.darkAccent),
                    const SizedBox(height: 12),
                    Text(
                      'Verify Your Email',
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'We sent a 6-digit code to ${_maskEmail(widget.initialEmail)}.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Email verification establishes ownership of your email address.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _otpCtrl,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      maxLength: 6,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 8,
                      ),
                      decoration: const InputDecoration(
                        labelText: '6-Digit Verification Code',
                        counterText: '',
                      ),
                      onSubmitted: (_) => _verifyOtp(),
                    ),
                    const SizedBox(height: 12),
                    if (_statusMsg != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          _statusMsg!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _isError ? AppTokens.error : AppTokens.success,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    FilledButton(
                      onPressed: _busy ? null : _verifyOtp,
                      child: Text(_busy ? 'Verifying...' : 'Verify Email'),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        TextButton(
                          onPressed: _cooldownSeconds > 0 || _busy
                              ? null
                              : _resendOtp,
                          child: Text(_cooldownSeconds > 0
                              ? 'Resend in ${_cooldownSeconds}s'
                              : 'Resend OTP'),
                        ),
                        TextButton(
                          onPressed: () => context.go('/auth'),
                          child: const Text('Change Email'),
                        ),
                      ],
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

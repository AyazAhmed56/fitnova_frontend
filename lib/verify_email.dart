import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_gate.dart';
import 'theme/app_background.dart';
import 'theme/app_theme.dart';
import 'widgets/design.dart';

/// Confirms a new account with the 6-digit code from the sign-up email. The
/// same email also holds a confirmation link, so either one works.
class VerifyEmailScreen extends StatefulWidget {
  final String email;

  /// Send a fresh code as soon as the screen opens (used after a login that
  /// was refused because the email is not confirmed yet).
  final bool resendOnOpen;

  const VerifyEmailScreen({
    super.key,
    required this.email,
    this.resendOnOpen = false,
  });

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _code = TextEditingController();
  final _auth = Supabase.instance.client.auth;
  StreamSubscription<AuthState>? _sub;
  Timer? _timer;
  int _wait = 0;
  bool _busy = false;
  String? _error;
  String? _info;

  @override
  void initState() {
    super.initState();
    // The link in the email signs the user in too (possibly in another tab).
    _sub = _auth.onAuthStateChange.listen((state) {
      if (state.session?.user.emailConfirmedAt != null) _done();
    });
    if (widget.resendOnOpen) {
      _resend();
    } else {
      _startWait();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startWait() {
    _timer?.cancel();
    setState(() => _wait = 45);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _wait--);
      if (_wait <= 0) t.cancel();
    });
  }

  void _done() {
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthGate()),
      (_) => false,
    );
  }

  Future<void> _verify() async {
    final token = _code.text.trim();
    if (token.length < 6) {
      setState(() => _error = 'Enter the 6-digit code from the email.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _auth.verifyOTP(
        type: OtpType.signup,
        email: widget.email,
        token: token,
      );
      _done();
    } on AuthException catch (e) {
      if (mounted) {
        setState(() => _error = e.message.toLowerCase().contains('expired')
            ? 'That code has expired. Request a new one.'
            : 'That code is not correct. Check the email and try again.');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not verify. Please try again.');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _resend() async {
    setState(() {
      _error = null;
      _info = null;
    });
    try {
      await _auth.resend(type: OtpType.signup, email: widget.email);
      if (mounted) setState(() => _info = 'A new code is on its way.');
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Could not send the email. Try again shortly.');
      }
    }
    _startWait();
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground.main(
      child: Scaffold(
        appBar: AppBar(),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.mark_email_unread_outlined,
                      size: 56,
                      color: AppColors.primary,
                    ),
                    const SizedBox(height: 16),
                    Text('Verify your email', style: headingStyle),
                    const SizedBox(height: 8),
                    Text(
                      'We sent a 6-digit code to ${widget.email}. Enter it '
                      'below, or tap the confirmation link in the same email.',
                      style: mutedStyle.copyWith(fontSize: 13),
                    ),
                    const SizedBox(height: 22),
                    TextField(
                      controller: _code,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      maxLength: 8,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: const TextStyle(
                        fontSize: 26,
                        letterSpacing: 8,
                        fontWeight: FontWeight.w800,
                      ),
                      decoration: const InputDecoration(
                        counterText: '',
                        hintText: '······',
                      ),
                      onSubmitted: (_) => _verify(),
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    if (_info != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _info!,
                          style: TextStyle(color: AppColors.primary),
                        ),
                      ),
                    const SizedBox(height: 16),
                    PrimaryButton('Verify', busy: _busy, onPressed: _verify),
                    TextButton(
                      onPressed: _wait > 0 ? null : _resend,
                      child: Text(
                        _wait > 0 ? 'Resend code in ${_wait}s' : 'Resend code',
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: const Text('Back to login'),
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

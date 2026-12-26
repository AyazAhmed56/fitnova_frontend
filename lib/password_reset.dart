import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_gate.dart';
import 'services/auth_service.dart';
import 'theme/app_background.dart';
import 'theme/app_theme.dart';
import 'widgets/design.dart';

/// Shows the message of an auth error without technical details.
String _reason(Object e) {
  final text = e is AuthException ? e.message : '$e';
  if (text.toLowerCase().contains('rate limit') ||
      text.contains('over_email_send_rate_limit')) {
    return 'Too many requests. Please wait a few minutes and try again.';
  }
  if (e is AuthException) return e.message;
  return 'Check your connection and try again.';
}

class _AuthPage extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;

  const _AuthPage({
    required this.title,
    required this.subtitle,
    required this.children,
  });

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
                    Text(title, style: headingStyle),
                    const SizedBox(height: 8),
                    Text(subtitle, style: mutedStyle),
                    const SizedBox(height: 22),
                    ...children,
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

/// Step 1: ask for the email and send the reset link.
class ForgotPasswordScreen extends StatefulWidget {
  final String email;
  const ForgotPasswordScreen({super.key, this.email = ''});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final _email = TextEditingController(text: widget.email.trim());
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AuthService().sendPasswordReset(_email.text);
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) setState(() => _error = _reason(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) {
      return _AuthPage(
        title: 'Check your email',
        subtitle:
            'If ${_email.text.trim()} has a FitNova account, we sent a link to '
            'reset the password. Open it on this device. Check your spam '
            'folder if it does not arrive in a few minutes.',
        children: [
          const Icon(Icons.mark_email_read_outlined,
              size: 56, color: AppColors.primary),
          const SizedBox(height: 22),
          PrimaryButton('Back to login', onPressed: () => Navigator.pop(context)),
          TextButton(
            onPressed: () => setState(() => _sent = false),
            child: const Text('Use a different email'),
          ),
        ],
      );
    }

    return _AuthPage(
      title: 'Forgot password?',
      subtitle: 'Enter your email and we will send you a link to choose a new '
          'password.',
      children: [
        Form(
          key: _form,
          child: TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _send(),
            decoration: const InputDecoration(hintText: 'Email'),
            validator: (v) {
              final text = v?.trim() ?? '';
              return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)
                  ? null
                  : 'Enter a valid email';
            },
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_error!, style: const TextStyle(color: Colors.red)),
          ),
        const SizedBox(height: 18),
        PrimaryButton('Send reset link', busy: _busy, onPressed: _send),
      ],
    );
  }
}

/// Step 2: shown when the emailed link opens the app.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  bool _hide = true;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AuthService().setNewPassword(_password.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password changed. You are signed in.')),
      );
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AuthGate()),
        (route) => false,
      );
      return;
    } catch (e) {
      if (mounted) setState(() => _error = _reason(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return _AuthPage(
      title: 'Choose a new password',
      subtitle: 'Use at least 6 characters.',
      children: [
        Form(
          key: _form,
          child: Column(
            children: [
              TextFormField(
                controller: _password,
                obscureText: _hide,
                decoration: InputDecoration(
                  hintText: 'New password',
                  suffixIcon: IconButton(
                    tooltip: _hide ? 'Show password' : 'Hide password',
                    icon: Icon(
                      _hide ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                    ),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                ),
                validator: (v) =>
                    (v ?? '').length < 6 ? 'Minimum 6 characters' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirm,
                obscureText: _hide,
                decoration: const InputDecoration(hintText: 'Repeat password'),
                onFieldSubmitted: (_) => _save(),
                validator: (v) =>
                    v != _password.text ? 'Passwords do not match' : null,
              ),
            ],
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_error!, style: const TextStyle(color: Colors.red)),
          ),
        const SizedBox(height: 18),
        PrimaryButton('Save new password', busy: _busy, onPressed: _save),
      ],
    );
  }
}

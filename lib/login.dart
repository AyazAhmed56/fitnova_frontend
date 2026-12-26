import 'theme/app_background.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fitnova/auth_gate.dart';
import '../../services/auth_service.dart';
import 'password_reset.dart';
import 'signup.dart';
import 'verify_email.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final AuthService authService = AuthService();
  final _formKey = GlobalKey<FormState>();

  bool isLoading = false;
  bool obscurePassword = true;
  bool _googleAuthInProgress = false;
  late final StreamSubscription<AuthState> _authSubscription;

  static const Color forest = Color(0xFF235844);
  static const Color forestDark = Color(0xFF14342A);
  static const Color sage = Color(0xFFE8F0E5);
  static const Color ink = Color(0xFF1F4F39);
  static const Color muted = Color(0xFF6B907F);
  static const Color fieldBorder = Color(0xFFE2E9E0);

  @override
  void initState() {
    super.initState();
    _authSubscription = authService.authStateChanges.listen((data) {
      if (data.event == AuthChangeEvent.signedIn &&
          _googleAuthInProgress &&
          mounted) {
        _googleAuthInProgress = false;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const AuthGate()),
          (route) => false,
        );
      }
    });
  }

  Future<void> signInWithGoogle() async {
    if (isLoading || _googleAuthInProgress) return;

    setState(() {
      isLoading = true;
      _googleAuthInProgress = true;
    });

    try {
      final launched = await authService.signInWithGoogle();
      if (!launched) {
        _googleAuthInProgress = false;
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not open Google sign-in. Please try again.'),
            ),
          );
        }
      }
    } catch (e) {
      _googleAuthInProgress = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> login() async {
    if (!_formKey.currentState!.validate()) return;

    try {
      setState(() => isLoading = true);

      await authService.login(
        email: emailController.text.trim(),
        password: passwordController.text.trim(),
      );

      final user = Supabase.instance.client.auth.currentUser;
      if (user == null || user.emailConfirmedAt == null) {
        await Supabase.instance.client.auth.signOut();
        _verify();
        return;
      }

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const AuthGate()),
        );
      }
    } catch (e) {
      if (e is AuthException &&
          e.message.toLowerCase().contains('not confirmed')) {
        _verify();
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e is AuthException ? e.message : '$e')),
        );
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _verify() {
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VerifyEmailScreen(
          email: emailController.text.trim(),
          resendOnOpen: true,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration({
    required String hint,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: Color(0xFF7C8389),
        fontSize: 13,
        letterSpacing: 1.1,
        fontWeight: FontWeight.w500,
      ),
      filled: true,
      fillColor: const Color(0xFFFBFCF9),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 19,
        vertical: 15,
      ),
      suffixIcon: suffix,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: fieldBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: fieldBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: forest, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground.main(child: Scaffold(
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            final headerHeight = (height * .22).clamp(170.0, 210.0);

            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: height),
                child: Column(
                  children: [
                    SizedBox(
                      height: headerHeight,
                      child: _AuthHeader(
                        title: 'Login',
                        subtitle:
                            'Welcome back! Continue your fitness journey.',
                        rightLabel: 'Register',
                        onBack: () => Navigator.maybePop(context),
                        onRightTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const SignupScreen(),
                            ),
                          );
                        },
                      ),
                    ),
                    Container(
                      width: double.infinity,
                      constraints: BoxConstraints(
                        minHeight: height - headerHeight + 30,
                      ),
                      padding: EdgeInsets.fromLTRB(
                        width * .065,
                        34,
                        width * .065,
                        26,
                      ),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(40),
                        ),
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 3),
                            TextFormField(
                              controller: emailController,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.email],
                              textInputAction: TextInputAction.next,
                              style: const TextStyle(
                                color: Color(0xFF1F2933),
                                fontSize: 14,
                                letterSpacing: .5,
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Enter your email';
                                }
                                if (!RegExp(
                                  r'^[\w-.]+@([\w-]+\.)+[\w-]{2,4}$',
                                ).hasMatch(value.trim())) {
                                  return 'Enter a valid email';
                                }
                                return null;
                              },
                              decoration: _fieldDecoration(
                                hint: 'Email / Username',
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: passwordController,
                              obscureText: obscurePassword,
                              autofillHints: const [AutofillHints.password],
                              textInputAction: TextInputAction.done,
                              style: const TextStyle(
                                color: Color(0xFF1F2933),
                                fontSize: 14,
                                letterSpacing: .5,
                              ),
                              validator: (value) {
                                if (value == null || value.length < 6) {
                                  return 'Minimum 6 characters';
                                }
                                return null;
                              },
                              decoration: _fieldDecoration(
                                hint: 'Password',
                                suffix: IconButton(
                                  onPressed: () => setState(
                                    () => obscurePassword = !obscurePassword,
                                  ),
                                  icon: Icon(
                                    obscurePassword
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    color: muted,
                                    size: 19,
                                  ),
                                ),
                              ),
                              onFieldSubmitted: (_) => login(),
                            ),
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: isLoading
                                    ? null
                                    : () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => ForgotPasswordScreen(
                                            email: emailController.text,
                                          ),
                                        ),
                                      ),
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFF1F2933),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 4,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: const Text(
                                  'Forgot Password?',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: .7,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            _PrimaryAuthButton(
                              title: 'Login',
                              loading: isLoading && !_googleAuthInProgress,
                              onPressed: isLoading ? null : login,
                            ),
                            const SizedBox(height: 48),
                            _SocialAuthButton(
                              label: 'Continue with Google',
                              asset: 'assets/google.png',
                              onPressed: (isLoading || _googleAuthInProgress)
                                  ? null
                                  : signInWithGoogle,
                            ),
                            const SizedBox(height: 23),
                            Center(
                              child: Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  const Text(
                                    "Don't have an account? ",
                                    style: TextStyle(
                                      color: Color(0xFF1F2933),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const SignupScreen(),
                                        ),
                                      );
                                    },
                                    child: const Text(
                                      'Sign Up',
                                      style: TextStyle(
                                        color: Color(0xFF1F2933),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ));
  }
}

class _AuthHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final String rightLabel;
  final VoidCallback onBack;
  final VoidCallback onRightTap;

  const _AuthHeader({
    required this.title,
    required this.subtitle,
    required this.rightLabel,
    required this.onBack,
    required this.onRightTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: const Color(0xFFE8F0E5),
      padding: const EdgeInsets.fromLTRB(14, 8, 18, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: onBack,
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(
                  minWidth: 35,
                  minHeight: 35,
                ),
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  color: Color(0xFF235844),
                  size: 22,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: onRightTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: 8,
                  ),
                  child: Text(
                    rightLabel,
                    style: const TextStyle(
                      color: Color(0xFF6B7280),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF6B7280),
              fontSize: 25,
              fontWeight: FontWeight.w800,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            subtitle,
            style: const TextStyle(
              color: Color(0xFF1F2933),
              fontSize: 11,
              height: 1.35,
              letterSpacing: .7,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryAuthButton extends StatelessWidget {
  final String title;
  final bool loading;
  final VoidCallback? onPressed;

  const _PrimaryAuthButton({
    required this.title,
    required this.loading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF235844),
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFF8AB8A3),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        child: loading
            ? const SizedBox(
                height: 21,
                width: 21,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .4,
                ),
              ),
      ),
    );
  }
}

class _SocialAuthButton extends StatelessWidget {
  final String label;
  final String? asset;
  final IconData? icon;
  final Color iconColor;
  final VoidCallback? onPressed;

  const _SocialAuthButton({
    required this.label,
    this.asset,
    this.icon,
    this.iconColor = const Color(0xFF235844),
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      child: Material(
        color: Colors.white,
        elevation: 0.5,
        shadowColor: Colors.black.withOpacity(.12),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 23),
            child: Row(
              children: [
                if (asset != null)
                  Image.asset(
                    asset!,
                    width: 21,
                    height: 21,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.g_mobiledata_rounded,
                      color: Color(0xFF4285F4),
                      size: 27,
                    ),
                  )
                else
                  Icon(icon, color: iconColor, size: 24),
                Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: const TextStyle(
                        color: Color(0xFF1F2933),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: .5,
                      ),
                    ),
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_rounded,
                  color: Color(0xFF1F4F39),
                  size: 17,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

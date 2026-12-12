import 'theme/app_background.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'login.dart';
import 'signup.dart';

class SignInScreen extends StatelessWidget {
  const SignInScreen({super.key});

  static const Color forest = Color(0xFF235844);
  static const Color white = Color(0xFFFFFFFF);

  @override
  Widget build(BuildContext context) {
    return AppBackground.main(child: Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final sw = constraints.maxWidth;
          final sh = constraints.maxHeight;

          final panelHeight = sh * 0.35;

          return Stack(
            children: [
              // White background
              

              // Logo and branding section
              Positioned(
                top: MediaQuery.of(context).padding.top + sh * 0.005,
                left: 0,
                right: 0,
                height: sh * 0.415,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Fitness illustration logo
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(28),
                        ),
                        child: Image.asset(
                          'assets/logo.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),

                    SizedBox(height: sh * 0.002),

                    // FitNova wordmark
                    Text(
                      'FitNova',
                      style: GoogleFonts.coiny(
                        fontSize: (sw * 0.145).clamp(36.0, 64.0),
                        fontWeight: FontWeight.w400,
                        color: Color(0xFF1F2933),
                        height: 1,
                      ),
                    ),
                  ],
                ),
              ),

              // Bottom green welcome panel
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: panelHeight,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: sw * 0.055),
                  decoration: const BoxDecoration(
                    color: forest,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(40),
                      topRight: Radius.circular(40),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(height: sh * 0.025),

                        // Welcome heading
                        Text(
                          'Welcome',
                          style: GoogleFonts.inter(
                            fontSize: (sw * 0.073).clamp(23.0, 32.0),
                            fontWeight: FontWeight.w700,
                            color: white,
                          ),
                        ),

                        SizedBox(height: sh * 0.012),

                        // Description
                        Text(
                          'Your fitness, nutrition, and\n'
                          'wellness journey all in one place.',
                          style: GoogleFonts.inter(
                            fontSize: (sw * 0.038).clamp(13.0, 17.0),
                            fontWeight: FontWeight.w500,
                            color: white,
                            height: 1.45,
                          ),
                        ),

                        SizedBox(height: sh * 0.032),

                        // Signup button
                        _buildButton(
                          context: context,
                          title: 'SignUp',
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const SignupScreen(),
                              ),
                            );
                          },
                          sw: sw,
                        ),

                        SizedBox(height: sh * 0.014),

                        // Login button
                        _buildButton(
                          context: context,
                          title: 'Login',
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const LoginScreen(),
                              ),
                            );
                          },
                          sw: sw,
                        ),

                        const Spacer(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ));
  }

  Widget _buildButton({
    required BuildContext context,
    required String title,
    required VoidCallback onPressed,
    required double sw,
  }) {
    return SizedBox(
      width: double.infinity,
      height: (MediaQuery.of(context).size.height * 0.061).clamp(46.0, 58.0),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: white,
          foregroundColor: forest,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Text(
          title,
          style: GoogleFonts.inter(
            fontSize: (sw * 0.04).clamp(14.0, 18.0),
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}

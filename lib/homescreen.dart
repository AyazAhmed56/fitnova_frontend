import 'dart:math' as math;

import 'theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fitnova/welcome/welcome_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: brandBackdrop,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final sw = constraints.maxWidth;
              final sh = constraints.maxHeight;
              final logoSize = math.min(sw * 0.86, sh * 0.52).clamp(200.0, 420.0);

              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: sw * 0.07),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOutCubic,
                      builder: (context, t, child) => Opacity(
                        opacity: t,
                        child: Transform.translate(
                          offset: Offset(0, 24 * (1 - t)),
                          child: child,
                        ),
                      ),
                      child: Column(
                        children: [
                          const Spacer(flex: 2),
                          // The gold mark sits directly on the background.
                          Image.asset(
                            'assets/logo.png',
                            width: logoSize,
                            height: logoSize,
                            semanticLabel: 'FitNova',
                          ),
                          Text(
                            'Smarter fitness. Better nutrition. Stronger you.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: (sw * 0.032).clamp(11.0, 14.0),
                              fontWeight: FontWeight.w500,
                              color: Colors.white70,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const Spacer(flex: 2),
                          SizedBox(
                            width: double.infinity,
                            height: 54,
                            child: ElevatedButton(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const WelcomeScreen(),
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.accent,
                                foregroundColor: AppColors.primaryDark,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(30),
                                ),
                              ),
                              child: Text(
                                'Get Started',
                                style: GoogleFonts.inter(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const Spacer(),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

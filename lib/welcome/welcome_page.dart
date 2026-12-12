import '../theme/app_background.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class WelcomePage extends StatelessWidget {
  final String image;
  final String title;
  final String subtitle;
  final String description;
  final int pageIndex;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  const WelcomePage({
    super.key,
    required this.image,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.pageIndex,
    required this.onNext,
    required this.onSkip,
  });

  static const Color forest = Color(0xFF235844);
  static const Color sage = Color(0xFFE8F0E5);

  @override
  Widget build(BuildContext context) {
    return AppBackground.main(child: Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final sw = constraints.maxWidth;
            final sh = constraints.maxHeight;

            // Responsive dimensions
            final horizontalPadding = (sw * 0.055).clamp(16.0, 28.0);

            final imageHeight = (sh * 0.46).clamp(190.0, 440.0);

            final titleSize = (sw * 0.105).clamp(28.0, 48.0);
            final subtitleSize = (sw * 0.034).clamp(12.0, 16.0);
            final descriptionSize = (sw * 0.035).clamp(12.0, 16.0);

            final buttonWidth = (sw * 0.48).clamp(155.0, 210.0);
            final buttonHeight = (sh * 0.061).clamp(44.0, 58.0);

            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: sh),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: horizontalPadding,
                        vertical: 8,
                      ),
                      child: Column(
                        children: [
                          // SKIP BUTTON
                          Align(
                            alignment: Alignment.topRight,
                            child: TextButton(
                              onPressed: onSkip,
                              style: TextButton.styleFrom(
                                foregroundColor: forest,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                minimumSize: const Size(45, 32),
                              ),
                              child: Text(
                                'Skip',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1F2933),
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 8),

                          // ILLUSTRATION
                          SizedBox(
                            width: double.infinity,
                            height: imageHeight,
                            child: Center(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: sw * 0.92,
                                  maxHeight: imageHeight,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(28),
                                  ),
                                  child: Image.asset(
                                    image,
                                    fit: BoxFit.contain,
                                    alignment: Alignment.center,
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 8),

                          // TITLE
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              title,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.coiny(
                                fontSize: titleSize,
                                fontWeight: FontWeight.w400,
                                color: Color(0xFF1F2933),
                                height: 1.1,
                              ),
                            ),
                          ),

                          const SizedBox(height: 10),

                          // SUBTITLE
                          Text(
                            subtitle,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: subtitleSize,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1F2933),
                              letterSpacing: 0.8,
                            ),
                          ),

                          const SizedBox(height: 12),

                          // DESCRIPTION
                          Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: sw * 0.025,
                            ),
                            child: Text(
                              description,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                fontSize: descriptionSize,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1F2933),
                                letterSpacing: 0.5,
                                height: 1.45,
                              ),
                            ),
                          ),

                          SizedBox(height: (sh * 0.035).clamp(12.0, 28.0)),

                          // NEXT BUTTON
                          SizedBox(
                            width: buttonWidth,
                            height: buttonHeight,
                            child: ElevatedButton(
                              onPressed: onNext,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: forest,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(40),
                                ),
                              ),
                              child: Text(
                                'Next',
                                style: GoogleFonts.inter(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 20),

                          // PAGE INDICATORS
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(3, (index) {
                              final selected = index == pageIndex;

                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                ),
                                width: selected ? 9 : 7,
                                height: selected ? 9 : 7,
                                decoration: BoxDecoration(
                                  color: selected ? forest : sage,
                                  shape: BoxShape.circle,
                                ),
                              );
                            }),
                          ),

                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ));
  }
}

// import 'package:fitnova/login.dart';
// import 'package:flutter/material.dart';

// class HomeScreen extends StatelessWidget {
//   const HomeScreen({super.key});

//   @override
//   Widget build(BuildContext context) {
//     const Color primaryGreen = Color(0xFF355C3B);
//     const Color secondaryGreen = Color(0xFF4F7A57);
//     const Color darkGreen = Color(0xFF1E4027);

//     const Color headingColor = Color(0xFF1E2B22);
//     const Color subtitleColor = Color(0xFF5F6C63);
//     const Color accentText = Color(0xFF4F7A57);
//     return Container(
//       width: double.infinity,
//       height: double.infinity,
//       decoration: BoxDecoration(
//         image: DecorationImage(
//           image: AssetImage('assets/main_background.png'),
//           fit: BoxFit.cover,
//           colorFilter: ColorFilter.mode(
//             Colors.white.withOpacity(0.9),
//             BlendMode.modulate,
//           ),
//         ),
//       ),
//       child: Scaffold(
//         backgroundColor: Colors.transparent,
//         body: SafeArea(
//           child: LayoutBuilder(
//             builder: (context, constraints) {
//               final sw = constraints.maxWidth;
//               final sh = constraints.maxHeight;

//               return SingleChildScrollView(
//                 child: Padding(
//                   padding: EdgeInsets.symmetric(
//                     horizontal: sw * 0.08,
//                     vertical: sh * .3,
//                   ),
//                   child: Center(
//                     child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.center,
//                       mainAxisAlignment: MainAxisAlignment.center,
//                       children: [
//                         Text(
//                           "Your Personal",
//                           style: TextStyle(
//                             fontSize: sw * .085,
//                             fontWeight: FontWeight.bold,
//                             color: headingColor,
//                             letterSpacing: .3,
//                           ),
//                         ),

//                         ShaderMask(
//                           shaderCallback: (bounds) {
//                             return const LinearGradient(
//                               colors: [primaryGreen, secondaryGreen, darkGreen],
//                             ).createShader(bounds);
//                           },
//                           child: Text(
//                             "Fitness Planner",
//                             style: TextStyle(
//                               fontSize: sw * .085,
//                               fontWeight: FontWeight.bold,
//                               color: Colors.white,
//                             ),
//                           ),
//                         ),

//                         SizedBox(height: sh * 0.02),

//                         Text(
//                           "AI-powered diet, workout and wellness",
//                           textAlign: TextAlign.center,
//                           style: TextStyle(
//                             fontSize: sw * .043,
//                             color: subtitleColor,
//                             height: 1.4,
//                           ),
//                         ),

//                         SizedBox(height: sh * .006),

//                         Text(
//                           "plans personalized to your goals",
//                           textAlign: TextAlign.center,
//                           style: TextStyle(
//                             fontSize: sw * .043,
//                             color: accentText,
//                             fontWeight: FontWeight.w600,
//                           ),
//                         ),

//                         SizedBox(height: sh * 0.08),

//                         SizedBox(
//                           width: double.infinity,
//                           height: sh * .068,
//                           child: ElevatedButton(
//                             style: ElevatedButton.styleFrom(
//                               padding: EdgeInsets.zero,
//                               backgroundColor: Colors.transparent,
//                               shadowColor: Colors.transparent,
//                               shape: RoundedRectangleBorder(
//                                 borderRadius: BorderRadius.circular(18),
//                               ),
//                             ),
//                             onPressed: () {
//                               Navigator.push(
//                                 context,
//                                 MaterialPageRoute(
//                                   builder: (_) => const LoginScreen(),
//                                 ),
//                               );
//                             },
//                             child: Ink(
//                               decoration: BoxDecoration(
//                                 borderRadius: BorderRadius.circular(13),
//                                 gradient: const LinearGradient(
//                                   begin: Alignment.topLeft,
//                                   end: Alignment.bottomRight,
//                                   colors: [
//                                     primaryGreen,
//                                     secondaryGreen,
//                                     darkGreen,
//                                   ],
//                                 ),
//                                 boxShadow: [
//                                   BoxShadow(
//                                     color: primaryGreen.withOpacity(.35),
//                                     blurRadius: 20,
//                                     offset: const Offset(0, 8),
//                                   ),
//                                 ],
//                               ),
//                               child: Center(
//                                 child: Text(
//                                   "Get Started",
//                                   style: TextStyle(
//                                     color: Colors.white,
//                                     fontSize: sw * .045,
//                                     fontWeight: FontWeight.bold,
//                                     letterSpacing: .3,
//                                   ),
//                                 ),
//                               ),
//                             ),
//                           ),
//                         ),
//                       ],
//                     ),
//                   ),
//                 ),
//               );
//             },
//           ),
//         ),
//       ),
//     );
//   }
// }

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fitnova/welcome/welcome_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const Color sage = Color(0xFFE8F0E5);
  static const Color forest = Color(0xFF245844);
  static const Color gold = Color(0xFFEBC579);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: sage,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final sw = constraints.maxWidth;
            final sh = constraints.maxHeight;

            final circleSize = sw * 1.07;
            final logoSize = (sw * 0.145).clamp(38.0, 64.0);
            final taglineSize = (sw * 0.032).clamp(9.0, 14.0);
            final buttonHeight = (sh * 0.065).clamp(46.0, 58.0);

            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                // Background
                const Positioned.fill(child: ColoredBox(color: sage)),

                // Top-left forest circle
                Positioned(
                  left: -circleSize * 0.45,
                  top: -circleSize * 0.40,
                  child: Container(
                    width: circleSize,
                    height: circleSize,
                    decoration: const BoxDecoration(
                      color: forest,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),

                // Bottom-right gold circle
                Positioned(
                  right: -circleSize * 0.30,
                  bottom: -circleSize * 0.42,
                  child: Container(
                    width: circleSize * 0.85,
                    height: circleSize * 0.85,
                    decoration: const BoxDecoration(
                      color: gold,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),

                // Center content
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: sw * 0.07),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // FitNova logo
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'FitNova',
                              style: GoogleFonts.coiny(
                                fontSize: logoSize,
                                fontWeight: FontWeight.w400,
                                color: forest,
                                height: 1,
                              ),
                            ),
                          ),

                          SizedBox(height: sh * 0.012),

                          // Tagline
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Smarter fitness. Better nutrition. Stronger you.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                fontSize: taglineSize,
                                fontWeight: FontWeight.w700,
                                color: forest,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ),

                          SizedBox(height: sh * 0.13),

                          // Get Started button
                          SizedBox(
                            width: double.infinity,
                            height: buttonHeight,
                            child: ElevatedButton(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const WelcomeScreen(),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: forest,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(30),
                                ),
                              ),
                              child: Text(
                                'Get Started',
                                style: GoogleFonts.inter(
                                  fontSize: (sw * 0.041).clamp(14.0, 18.0),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

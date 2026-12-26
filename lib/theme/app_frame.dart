import '../theme/app_theme.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Keeps every screen at a readable width on tablets and desktop browsers.
///
/// The screens size text and spacing from the screen width, so the reported
/// MediaQuery size is narrowed together with the visible area. Phones are
/// narrower than [maxWidth] and are not affected.
class AppFrame extends StatelessWidget {
  static const double maxWidth = 520;

  final Widget child;

  const AppFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // Short windows get a narrower frame, so the layout keeps phone-like
    // proportions and width-based decorations do not overlap the content.
    final width = (media.size.height * 0.56).clamp(360.0, maxWidth);

    // Phones (and narrow browser windows) use the full width.
    if (media.size.width <= math.max(width, maxWidth)) return child;

    return ColoredBox(
      color: AppColors.tint,
      child: Center(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            boxShadow: [BoxShadow(color: Color(0x2214342A), blurRadius: 32)],
          ),
          child: SizedBox(
            width: width,
            child: ClipRect(
              child: MediaQuery(
                data: media.copyWith(size: Size(width, media.size.height)),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import '../theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';

/// Soft colour gradient with glowing shapes behind a screen. It follows the
/// chosen look (light, dark or neon).
///
/// Wrap a Scaffold in it and leave the Scaffold and AppBar colors unset.
class AppBackground extends StatelessWidget {
  final Widget child;

  const AppBackground.diet({super.key, required this.child});
  const AppBackground.main({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.isDark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: AppColors.backdrop,
              ),
            ),
          ),
          Positioned(
            top: -90,
            right: -70,
            child: _Glow(AppColors.primary, 260),
          ),
          Positioned(
            bottom: 60,
            left: -110,
            child: _Glow(AppColors.accent, 240),
          ),
          Theme(
            data: theme.copyWith(
              scaffoldBackgroundColor: Colors.transparent,
              appBarTheme: theme.appBarTheme.copyWith(
                backgroundColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
              ),
            ),
            child: child,
          ),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  final Color color;
  final double size;
  const _Glow(this.color, this.size);

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: AppColors.isDark ? 0.22 : 0.20),
            color.withValues(alpha: 0),
          ],
        ),
      ),
    ),
  );
}

/// Workout screens use the same backdrop as the rest of the app.
class WorkoutBackground extends StatelessWidget {
  final Widget child;

  const WorkoutBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) => AppBackground.main(child: child);
}

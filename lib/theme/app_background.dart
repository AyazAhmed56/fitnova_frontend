import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';

/// A photo behind a whole screen, washed with white so text stays readable.
///
/// Wrap a Scaffold in it and leave the Scaffold and AppBar colors unset.
class AppBackground extends StatelessWidget {
  final String asset;

  /// How much of the photo shows through, from 0 to 1.
  final double opacity;
  final Widget child;

  /// Food flat lay, already light, so more of it can show.
  const AppBackground.diet({super.key, required this.child})
    : asset = 'assets/diet_background.jpg',
      opacity = 0.45;

  const AppBackground.main({super.key, required this.child})
    : asset = 'assets/main_background.jpg',
      opacity = 0.18;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ColoredBox(
      color: Colors.white,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            asset,
            fit: BoxFit.cover,
            opacity: AlwaysStoppedAnimation(opacity),
            gaplessPlayback: true,
            excludeFromSemantics: true,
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

/// Workout screens: the gym photo fills the app bar, with a clean page below.
///
/// The photo is too dark to sit behind body text.
class WorkoutBackground extends StatelessWidget {
  final Widget child;

  const WorkoutBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final header = MediaQuery.paddingOf(context).top + kToolbarHeight;

    return ColoredBox(
      color: AppColors.surface,
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: header,
            child: Image.asset(
              'assets/workout_background.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              color: AppColors.primaryDark.withValues(alpha: 0.55),
              colorBlendMode: BlendMode.srcATop,
              gaplessPlayback: true,
              excludeFromSemantics: true,
            ),
          ),
          Positioned.fill(
            child: Theme(
              data: theme.copyWith(
                scaffoldBackgroundColor: Colors.transparent,
                appBarTheme: theme.appBarTheme.copyWith(
                  backgroundColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  centerTitle: true,
                  systemOverlayStyle: SystemUiOverlayStyle.light,
                ),
              ),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

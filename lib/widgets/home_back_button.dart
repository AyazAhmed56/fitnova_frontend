import 'package:flutter/material.dart';

import '../mainscreen.dart';

/// Always visible back arrow. Plan generation clears the screens behind, so it
/// falls back to the home screen.
class HomeBackButton extends StatelessWidget {
  const HomeBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    return BackButton(
      onPressed: () => Navigator.canPop(context)
          ? Navigator.pop(context)
          : Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const MainScreen()),
            ),
    );
  }
}

import 'package:flutter/material.dart';
import 'welcome_page.dart';

class WelcomeScreen3 extends StatelessWidget {
  final VoidCallback onNext;
  final VoidCallback onSkip;

  const WelcomeScreen3({super.key, required this.onNext, required this.onSkip});

  @override
  Widget build(BuildContext context) {
    return WelcomePage(
      image: 'assets/ws3.svg',
      title: 'Nova Coach',
      subtitle: 'Your Personal AI Companion.',
      description:
          'Get smart guidance, personalized recommendations, and motivation whenever you need it.',
      pageIndex: 2,
      onNext: onNext,
      onSkip: onSkip,
    );
  }
}

import 'package:flutter/material.dart';
import 'welcome_page.dart';

class WelcomeScreen1 extends StatelessWidget {
  final VoidCallback onNext;
  final VoidCallback onSkip;

  const WelcomeScreen1({super.key, required this.onNext, required this.onSkip});

  @override
  Widget build(BuildContext context) {
    return WelcomePage(
      image: 'assets/ws1.svg',
      title: 'Fit Forward',
      subtitle: 'Your Fitness, Your Way.',
      description:
          'Build strength, stay active, and achieve your fitness goals with personalized workout plans.',
      pageIndex: 0,
      onNext: onNext,
      onSkip: onSkip,
    );
  }
}

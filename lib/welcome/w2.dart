import 'package:flutter/material.dart';
import 'welcome_page.dart';

class WelcomeScreen2 extends StatelessWidget {
  final VoidCallback onNext;
  final VoidCallback onSkip;

  const WelcomeScreen2({super.key, required this.onNext, required this.onSkip});

  @override
  Widget build(BuildContext context) {
    return WelcomePage(
      image: 'assets/ws2.svg',
      title: 'Fresh Fuel',
      subtitle: 'Eat Well. Feel Better.',
      description:
          'Discover personalized meal plans tailored to your taste, nutrition needs, and weekly budget.',
      pageIndex: 1,
      onNext: onNext,
      onSkip: onSkip,
    );
  }
}

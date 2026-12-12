import '../theme/app_background.dart';
import 'package:flutter/material.dart';
import 'package:fitnova/signin.dart';

import 'w1.dart';
import 'w2.dart';
import 'w3.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final PageController _pageController = PageController();

  int currentPage = 0;

  void _nextPage() {
    if (currentPage < 2) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    } else {
      _goToLogin();
    }
  }

  void _goToLogin() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const SignInScreen()),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground.main(child: Scaffold(
      body: PageView(
        controller: _pageController,
        onPageChanged: (index) {
          setState(() {
            currentPage = index;
          });
        },
        children: [
          WelcomeScreen1(onNext: _nextPage, onSkip: _goToLogin),
          WelcomeScreen2(onNext: _nextPage, onSkip: _goToLogin),
          WelcomeScreen3(onNext: _nextPage, onSkip: _goToLogin),
        ],
      ),
    ));
  }
}

import 'package:fitnova/ai_coach/ai_coach_screen.dart';
import 'package:fitnova/dashboard.dart';
import 'package:fitnova/diet_display/display_screen/diet_home.dart';
import 'package:fitnova/navigation/main_tab.dart';
import 'package:fitnova/progress/progress_screen.dart';
import 'package:fitnova/settings/settings.dart';
import 'package:fitnova/widgets/app_nav_bar.dart';
import 'package:fitnova/workout_display/display_screen/workout_home.dart';
import 'package:flutter/material.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  static const List<Widget> pages = [
    Dashboard(),
    DietHome(),
    AiCoachScreen(),
    WorkoutHome(),
    ProgressScreen(),
    Settings(),
  ];

  @override
  void initState() {
    super.initState();
    mainTab.value = 0;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    mainRoute = ModalRoute.of(context);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: mainTab,
      // Back returns to the Home tab before leaving the app.
      builder: (context, index, _) => PopScope(
        canPop: index == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) mainTab.value = 0;
        },
        child: Scaffold(
          body: IndexedStack(index: index, children: pages),
          bottomNavigationBar: const AppNavBar(),
        ),
      ),
    );
  }
}

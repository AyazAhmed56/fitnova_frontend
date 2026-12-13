import 'package:flutter/material.dart';

import '../navigation/main_tab.dart';
import '../theme/app_theme.dart';

class AppNavBar extends StatelessWidget {
  const AppNavBar({super.key});

  static const _items = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.restaurant_menu_outlined, Icons.restaurant_menu, 'Diet'),
    (Icons.smart_toy_outlined, Icons.smart_toy, 'AI Coach'),
    (Icons.fitness_center_outlined, Icons.fitness_center, 'Workout'),
    (Icons.insights_outlined, Icons.insights, 'Progress'),
    (Icons.person_outline, Icons.person, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 12,
      shadowColor: const Color(0x3314342A),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
        top: false,
        child: ValueListenableBuilder<int>(
          valueListenable: mainTab,
          builder: (context, current, _) => SizedBox(
            height: 64,
            child: Row(
              children: [
                for (var i = 0; i < _items.length; i++)
                  Expanded(child: _item(context, i, i == current)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, int i, bool selected) {
    final color = selected ? AppColors.primary : AppColors.muted;

    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: () => openTab(context, i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: selected ? AppColors.tint : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                selected ? _items[i].$2 : _items[i].$1,
                size: 23,
                color: color,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              _items[i].$3,
              maxLines: 1,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

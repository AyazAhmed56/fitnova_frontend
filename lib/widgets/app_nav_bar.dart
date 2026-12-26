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
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: AppColors.glow,
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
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
    final color = selected ? AppColors.onPrimary : AppColors.muted;

    return Semantics(
      selected: selected,
      button: true,
      label: _items[i].$3,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => openTab(context, i),
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              gradient: selected
                  ? LinearGradient(
                      colors: [
                        AppColors.primary,
                        Color.lerp(AppColors.primary, AppColors.accent, 0.45)!,
                      ],
                    )
                  : null,
              borderRadius: BorderRadius.circular(20),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.4),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScale(
                  scale: selected ? 1.12 : 1,
                  duration: const Duration(milliseconds: 260),
                  child: Icon(
                    selected ? _items[i].$2 : _items[i].$1,
                    size: 22,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _items[i].$3,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

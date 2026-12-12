import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../utils/plan_data.dart';
import '../../widgets/design.dart';
import '../../widgets/tracker.dart';

/// The diet screen layout. It only displays what it is given.
class DietView extends StatelessWidget {
  final List<Map<String, dynamic>> meals;
  final Map<String, dynamic> dailyTarget;
  final Set<String> done;
  final ValueChanged<Map<String, dynamic>> onMeal;
  final VoidCallback onGenerate;
  final VoidCallback onAllMeals;
  final List<Widget> more;

  const DietView({
    super.key,
    required this.meals,
    required this.dailyTarget,
    required this.done,
    required this.onMeal,
    required this.onGenerate,
    required this.onAllMeals,
    this.more = const [],
  });

  double _eaten(String key) => meals
      .where((m) => done.contains(mealId(m)))
      .fold(0, (sum, m) => sum + amount(m[key]));

  @override
  Widget build(BuildContext context) {
    final calories = amount(dailyTarget['calories']);
    final eaten = _eaten('calories');

    Widget macro(String label, String key) {
      final target = amount(dailyTarget[key]);
      final value = _eaten(key);
      return FillStat(
        label,
        target == 0 ? '--' : '${value.round()}/${target.round()}g',
        progress: target == 0 ? 0 : value / target,
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
      children: [
        Text('Eat well today', style: headingStyle.copyWith(fontSize: 23)),
        const Text(
          'Your personalized nutrition journey starts here.',
          style: mutedStyle,
        ),
        const SizedBox(height: 14),
        WeekCard(
          ring: ProgressRing(
            value: calories == 0 ? 0 : eaten / calories,
            label: calories == 0 ? '--\ncal' : '${eaten.round()}\ncal',
            size: 68,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            macro('Proteins', 'protein'),
            const SizedBox(width: 10),
            macro('Carbs', 'carbs'),
            const SizedBox(width: 10),
            macro('Fats', 'fat'),
          ],
        ),
        const SizedBox(height: 14),
        PrimaryButton('Generate my meals', onPressed: onGenerate),
        if (meals.isNotEmpty) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              Text("Today's Recipes", style: headingStyle.copyWith(fontSize: 17)),
              const Spacer(),
              IconButton(
                tooltip: 'Full meal plan',
                icon: const Icon(Icons.arrow_forward),
                onPressed: onAllMeals,
              ),
            ],
          ),
          GridView.count(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.88,
            children: [for (final meal in meals) _tile(meal)],
          ),
        ],
        if (more.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('More', style: headingStyle.copyWith(fontSize: 17)),
          const SizedBox(height: 10),
          ...more,
        ],
      ],
    );
  }

  Widget _tile(Map<String, dynamic> meal) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: SoftCard(
            padding: EdgeInsets.zero,
            onTap: () => onMeal(meal),
            child: SizedBox.expand(child: Photo(meal['imageUrl']?.toString())),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${meal['title'] ?? meal['type'] ?? ''}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: AppColors.ink),
        ),
      ],
    );
  }
}

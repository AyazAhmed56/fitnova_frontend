import 'package:flutter/material.dart';

import '../../utils/plan_data.dart';
import '../../widgets/design.dart';
import '../../widgets/fx.dart';
import '../../widgets/tracker.dart';

/// The diet screen layout. It only displays what it is given.
class DietView extends StatelessWidget {
  final List<Map<String, dynamic>> meals;
  final Map<String, dynamic> dailyTarget;
  final Set<String> done;
  final VoidCallback onGenerate;
  final VoidCallback onAllMeals;
  final List<Widget> more;

  /// Today's saved meal entries, including edits and extra food. Null when
  /// they could not be loaded; the ticks on this device are used then.
  final List<Map<String, dynamic>>? logged;

  /// Where meals are ticked off and water is added.
  final List<Widget> log;

  /// Shown above everything else (the nutrient search).
  final Widget? top;

  const DietView({
    super.key,
    required this.meals,
    required this.dailyTarget,
    required this.done,
    required this.onGenerate,
    required this.onAllMeals,
    this.more = const [],
    this.logged,
    this.log = const [],
    this.top,
  });

  static const _columns = {
    'calories': 'calories',
    'protein': 'protein_g',
    'carbs': 'carbs_g',
    'fat': 'fat_g',
  };

  double _eaten(String key) {
    final rows = logged;
    if (rows != null) {
      return rows
          .where((r) => r['status'] == 'completed')
          .fold(0, (sum, r) => sum + amount(r[_columns[key]]));
    }
    return meals
        .where((m) => done.contains(mealId(m)))
        .fold(0, (sum, m) => sum + amount(m[key]));
  }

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
        if (top != null) ...[top!, const SizedBox(height: 14)],
        FadeSlideIn(
          child: HeroCard(
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Eat well today',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Your personalised nutrition journey starts here.',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                ProgressRing(
                  value: calories == 0 ? 0 : eaten / calories,
                  label: calories == 0 ? '--\ncal' : '${eaten.round()}\ncal',
                  size: 84,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FadeSlideIn(index: 1, child: const WeekCard()),
        const SizedBox(height: 14),
        FadeSlideIn(
          index: 2,
          child: Row(
            children: [
              macro('Proteins', 'protein'),
              const SizedBox(width: 10),
              macro('Carbs', 'carbs'),
              const SizedBox(width: 10),
              macro('Fats', 'fat'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < log.length; i++)
          FadeSlideIn(index: 3 + i, child: log[i]),
        FadeSlideIn(
          index: 4,
          child: Row(
            children: [
              Expanded(
                child: PrimaryButton(
                  'Generate my meals',
                  onPressed: onGenerate,
                ),
              ),
              if (meals.isNotEmpty) ...[
                const SizedBox(width: 10),
                IconButton.outlined(
                  tooltip: 'Full meal plan',
                  icon: const Icon(Icons.calendar_view_day_outlined),
                  onPressed: onAllMeals,
                ),
              ],
            ],
          ),
        ),
        if (more.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('More', style: headingStyle.copyWith(fontSize: 17)),
          const SizedBox(height: 10),
          ...more,
        ],
      ],
    );
  }
}

import 'package:flutter/material.dart';

import 'theme/app_theme.dart';
import 'utils/plan_data.dart';
import 'widgets/design.dart';
import 'widgets/fx.dart';
import 'widgets/tracker.dart';

/// The home screen layout. It only displays what it is given.
class HomeView extends StatefulWidget {
  final String name;
  final List<Map<String, dynamic>> meals;
  final String waterTarget;
  final String calorieTarget;
  final List<Map<String, dynamic>> exercises;
  final Set<String> done;
  final ValueChanged<String> onToggle;
  final ValueChanged<Map<String, dynamic>> onMeal;
  final VoidCallback onDiet;
  final VoidCallback onWorkout;

  const HomeView({
    super.key,
    required this.name,
    required this.meals,
    required this.waterTarget,
    required this.calorieTarget,
    required this.exercises,
    required this.done,
    required this.onToggle,
    required this.onMeal,
    required this.onDiet,
    required this.onWorkout,
  });

  static String exerciseId(Map<String, dynamic> exercise) =>
      'ex:${exercise['exerciseName']}';

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  bool _gym = false;

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    return hour < 17 ? 'Good Afternoon' : 'Good Evening';
  }

  @override
  Widget build(BuildContext context) {
    final ids = [
      ...widget.meals.map(mealId),
      ...widget.exercises.map(HomeView.exerciseId),
    ];
    final progress = ids.isEmpty
        ? 0.0
        : ids.where(widget.done.contains).length / ids.length;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
      children: [
        FadeSlideIn(
          child: HeroCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$_greeting,',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        widget.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          height: 1.2,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        progress == 0
                            ? 'Tick off meals and exercises as you go.'
                            : progress < 1
                            ? "You're making great progress today!"
                            : 'Everything done. Brilliant work!',
                        style: const TextStyle(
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
                  value: progress,
                  label: '${(progress * 100).round()}%',
                  size: 92,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FadeSlideIn(
          index: 1,
          child: Row(
            children: [
              _stat(
                'Calorie\ntarget',
                Icons.local_fire_department,
                widget.calorieTarget,
                'kcal',
              ),
              const SizedBox(width: 14),
              _stat(
                'Drink\nWater',
                Icons.water_drop,
                widget.waterTarget,
                'litres',
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        FadeSlideIn(
          index: 2,
          child: SoftCard(
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [_tab("Today's Meal", false), _tab("Today's Gym", true)],
            ),
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(
                begin: Offset(_gym ? 0.06 : -0.06, 0),
                end: Offset.zero,
              ).animate(a),
              child: child,
            ),
          ),
          child: Column(
            key: ValueKey(_gym),
            children: _gym ? _exerciseCards() : _mealCards(),
          ),
        ),
      ],
    );
  }

  Widget _stat(String label, IconData icon, String target, String unit) {
    final number = amount(target);
    final text = number == 0
        ? '--'
        : number % 1 == 0
        ? '${number.toInt()}'
        : '$number';

    return Expanded(
      child: SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
                Icon(icon, color: AppColors.primary),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(text, style: headingStyle.copyWith(fontSize: 20)),
                const SizedBox(width: 6),
                Text(unit, style: mutedStyle),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _tab(String text, bool gym) {
    final selected = _gym == gym;
    return Expanded(
      child: Material(
        color: selected ? AppColors.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _gym = gym),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: selected ? AppColors.onPrimary : AppColors.primaryDark,
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _mealCards() {
    if (widget.meals.isEmpty) {
      return [
        LinkTile(Icons.restaurant_menu, 'Create your meal plan', widget.onDiet),
      ];
    }
    return [
      for (final meal in widget.meals)
        ListPhotoCard(
          image: meal['imageUrl']?.toString(),
          title: '${meal['type'] ?? 'Meal'}',
          subtitle: '${meal['title'] ?? ''}',
          footer: [meal['calories'], meal['time']]
              .where((e) => '${e ?? ''}'.isNotEmpty)
              .join('  •  '),
          done: widget.done.contains(mealId(meal)),
          onToggle: () => widget.onToggle(mealId(meal)),
          onTap: () => widget.onMeal(meal),
        ),
    ];
  }

  List<Widget> _exerciseCards() {
    if (widget.exercises.isEmpty) {
      return [
        LinkTile(
          Icons.fitness_center,
          'No exercises today. Open your workout plan',
          widget.onWorkout,
        ),
      ];
    }
    return [
      for (final exercise in widget.exercises)
        ListPhotoCard(
          image: exercise['gifUrl']?.toString(),
          icon: Icons.fitness_center,
          title: '${exercise['exerciseName'] ?? 'Exercise'}',
          subtitle: '${exercise['muscleGroup'] ?? ''}',
          footer: '${exercise['sets'] ?? ''} sets  •  '
              '${exercise['reps'] ?? exercise['duration'] ?? ''}',
          done: widget.done.contains(HomeView.exerciseId(exercise)),
          onToggle: () => widget.onToggle(HomeView.exerciseId(exercise)),
          onTap: widget.onWorkout,
        ),
    ];
  }
}

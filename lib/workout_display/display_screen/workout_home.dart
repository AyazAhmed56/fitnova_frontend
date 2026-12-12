import '../../theme/app_background.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../navigation/main_tab.dart';
import '../../planner_screens/workout_plan_setup.dart';
import '../../services/daily_log.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/design.dart';
import '../../widgets/tracker.dart';
import '../models/exercise_catalog_model.dart';
import '../models/workout_plan_model.dart';
import '../services/exercise_catalog_service.dart';
import '../services/workout_repository.dart';
import 'equipment_library.dart';
import 'exercise_details.dart';
import 'exercise_library.dart';
import 'today_workout_plan.dart';
import 'weekly_workout_plan.dart';
import 'workout_progress.dart';
import 'workout_search.dart';

class WorkoutHome extends StatefulWidget {
  const WorkoutHome({super.key});

  @override
  State<WorkoutHome> createState() => _WorkoutHomeState();
}

class _WorkoutHomeState extends State<WorkoutHome> {
  final _repository = WorkoutRepository.instance;

  late Future<WorkoutPlanModel?> _plan = _repository.getWorkoutPlan();
  late final Future<List<ExerciseCatalogModel>> _popular = _loadPopular();

  @override
  void initState() {
    super.initState();
    mainTab.addListener(_onTab);
    DailyLog.load();
  }

  @override
  void dispose() {
    mainTab.removeListener(_onTab);
    super.dispose();
  }

  void _onTab() {
    if (mainTab.value == 3) _refresh();
  }

  Future<List<ExerciseCatalogModel>> _loadPopular() async {
    try {
      final page = await ExerciseCatalogService.instance.getExercisesPage(
        page: 0,
        pageSize: 4,
      );
      return page.exercises;
    } catch (e) {
      debugPrint('Popular exercises error: $e');
      return [];
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _plan = _repository.getWorkoutPlan();
    });
    await _plan;
  }

  Future<void> _push(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return WorkoutBackground(child: Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Workout'),
        actions: [
          IconButton(
            tooltip: 'Search exercises',
            icon: const Icon(Icons.search),
            onPressed: () => _push(const WorkoutSearchScreen()),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<WorkoutPlanModel?>(
          future: _plan,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            var plan = snapshot.data;
            if (plan != null &&
                DateTime.now().isAfter(
                  plan.createdAt.add(SupabaseService.workoutPlanExpiry),
                )) {
              plan = null;
            }
            final today = plan?.getDay(
              DateFormat('EEEE', 'en_US').format(DateTime.now()),
            );
            final rest = today == null || today.restDay;

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
              children: [
                Text(
                  "Let's get moving!",
                  style: headingStyle.copyWith(fontSize: 23),
                ),
                const Text(
                  'Every workout brings you closer to your goal.',
                  style: mutedStyle,
                ),
                const SizedBox(height: 14),
                ValueListenableBuilder<Set<String>>(
                  valueListenable: DailyLog.done,
                  builder: (context, done, _) {
                    final all = today?.workout ?? [];
                    final count = all
                        .where((e) => done.contains('ex:${e.exerciseName}'))
                        .length;
                    return WeekCard(
                      ring: ProgressRing(
                        value: all.isEmpty ? 0 : count / all.length,
                        label: '$count/${all.length}\ndone',
                        size: 68,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),
                if (plan != null) ...[
                  Row(
                    children: [
                      FillStat('Exercises', '${today?.workout.length ?? 0}'),
                      const SizedBox(width: 10),
                      FillStat(
                        'Duration',
                        rest ? 'Rest day' : today.estimatedDuration,
                      ),
                      const SizedBox(width: 10),
                      FillStat('Cool Downs', '${today?.coolDown.length ?? 0}'),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],
                PrimaryButton(
                  'Generate my Workout Plan',
                  onPressed: () => _push(const WorkoutPlanSetup()),
                ),
                const SizedBox(height: 22),
                _popularSection(),
                const SizedBox(height: 14),
                Text('More', style: headingStyle.copyWith(fontSize: 17)),
                const SizedBox(height: 6),
                _link(
                  Icons.today,
                  "Today's plan",
                  () => _push(const TodayWorkoutPlan()),
                ),
                _link(
                  Icons.calendar_month,
                  'Weekly plan',
                  () => _push(const WeeklyWorkoutPlan()),
                ),
                _link(
                  Icons.handyman_outlined,
                  'Equipment library',
                  () => _push(EquipmentLibraryScreen()),
                ),
                _link(
                  Icons.show_chart,
                  'Progress',
                  () => _push(const WorkoutProgressScreen()),
                ),
              ],
            );
          },
        ),
      ),
    ));
  }

  Widget _popularSection() {
    return FutureBuilder<List<ExerciseCatalogModel>>(
      future: _popular,
      builder: (context, snapshot) {
        final exercises = snapshot.data ?? [];
        return Column(
          children: [
            Row(
              children: [
                Text(
                  'Popular Exercises',
                  style: headingStyle.copyWith(fontSize: 17),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Exercise library',
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: () => _push(const ExerciseLibraryScreen()),
                ),
              ],
            ),
            GridView.count(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.9,
              children: [for (final e in exercises) _exerciseTile(e)],
            ),
          ],
        );
      },
    );
  }

  Widget _exerciseTile(ExerciseCatalogModel exercise) {
    const placeholder = Icon(
      Icons.fitness_center,
      size: 40,
      color: AppColors.primary,
    );
    final gif = exercise.gifUrl ?? '';

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _push(ExerciseDetailsScreen(exercise: exercise)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: gif.isEmpty
                  ? placeholder
                  : Image.network(
                      gif,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => placeholder,
                    ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            exercise.exerciseName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: mutedStyle,
          ),
        ],
      ),
    );
  }

  Widget _link(IconData icon, String text, VoidCallback onTap) {
    return Card(
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      child: ListTile(
        leading: Icon(icon, color: AppColors.primary),
        title: Text(text),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

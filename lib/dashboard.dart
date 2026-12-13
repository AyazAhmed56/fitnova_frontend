import 'theme/app_background.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'diet_display/display_screen/mealreceipe.dart';
import 'home_view.dart';
import 'models/user_profile_model.dart';
import 'navigation/main_tab.dart';
import 'progress/repository.dart';
import 'services/daily_log.dart';
import 'services/supabase_service.dart';
import 'utils/plan_data.dart';

/// Loads today's data for the home screen.
class Dashboard extends StatefulWidget {
  const Dashboard({super.key});

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  final _service = SupabaseService();

  String _name = 'there';
  Map<String, dynamic>? _mealPlan;
  Map<String, dynamic>? _workoutPlan;
  bool _loading = true;
  bool _failed = false;

  Future<void> _recordSchedule(
    Map<String, dynamic>? meal,
    Map<String, dynamic>? workout,
    UserProfileModel? profile,
  ) async {
    try {
      await ProgressRepository.instance.recordSchedule(
        meal != null && !_service.isPlanExpired(meal) ? meal : null,
        workout != null && !_service.isPlanExpired(workout) ? workout : null,
        profile,
      );
    } catch (e) {
      debugPrint('Schedule not recorded: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    mainTab.addListener(_onTab);
    _load();
  }

  @override
  void dispose() {
    mainTab.removeListener(_onTab);
    super.dispose();
  }

  // Plans change on other tabs, so refresh when Home is shown again.
  void _onTab() {
    if (mainTab.value == 0) _load();
  }

  Future<void> _load() async {
    try {
      final uid = Supabase.instance.client.auth.currentUser!.id;
      await DailyLog.load();
      final profile = await _service.getUserProfile(uid);
      final meal = await _service.getMealPlan(uid);
      final workout = await _service.getWorkoutPlan(uid);
      _recordSchedule(meal, workout, profile);
      if (!mounted) return;

      final first = profile?.fullName.trim().split(RegExp(r'\s+')).first;
      setState(() {
        _name = first == null || first.isEmpty ? 'there' : first;
        _mealPlan = meal != null && !_service.isPlanExpired(meal) ? meal : null;
        _workoutPlan = workout != null && !_service.isPlanExpired(workout)
            ? workout
            : null;
        _loading = false;
        _failed = false;
      });
    } catch (e) {
      debugPrint('Home load error: $e');
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  /// A ticked meal is also saved to the progress history. Exercise ticks stay
  /// on this device: a workout counts only when it is logged.
  Future<void> _toggle(String id, List<Map<String, dynamic>> meals) async {
    final done = !DailyLog.done.value.contains(id);
    await DailyLog.toggle(id);
    for (final meal in meals) {
      if (mealId(meal) != id) continue;
      try {
        await ProgressRepository.instance.mealTicked(meal, done);
      } catch (e) {
        debugPrint('Meal not saved to progress: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Ticked, but not saved to progress.')),
          );
        }
      }
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const AppBackground.main(child: Scaffold(body: Center(child: CircularProgressIndicator())));
    }
    if (_failed) {
      return AppBackground.main(child: Scaffold(
        body: Center(
          child: TextButton(
            onPressed: _load,
            child: const Text('Could not load your day. Tap to retry.'),
          ),
        ),
      ));
    }

    final day = todayOfMealPlan(_mealPlan);
    final target = asMap(day['dailyTarget']);
    final weekday = DateFormat('EEEE', 'en_US').format(DateTime.now());
    final workout = asMap(asMap(_workoutPlan?['days'])[weekday])['workout'];

    return AppBackground.main(child: Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ValueListenableBuilder<Set<String>>(
            valueListenable: DailyLog.done,
            builder: (context, done, _) => HomeView(
              name: _name,
              meals: mealsOf(day),
              waterTarget: '${target['water'] ?? ''}',
              calorieTarget: '${target['calories'] ?? ''}',
              exercises: workout is List ? workout.map(asMap).toList() : [],
              done: done,
              onToggle: (id) => _toggle(id, mealsOf(day)),
              onMeal: (meal) => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MealRecipeScreen(meal: meal),
                ),
              ),
              onDiet: () => openTab(context, 1),
              onWorkout: () => openTab(context, 3),
            ),
          ),
        ),
      ),
    ));
  }
}

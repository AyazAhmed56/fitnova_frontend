import '../../theme/app_background.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../planner_screens/workout_plan_setup.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_nav_bar.dart';
import '../../widgets/design.dart';
import '../models/workout_day_model.dart';
import '../models/workout_plan_model.dart';
import '../services/workout_repository.dart';
import 'exercise_tutorial.dart';
import 'workout_day_details.dart';

/// The plan repeats weekly, so dates come from the current week and month.
class WeeklyWorkoutPlan extends StatefulWidget {
  const WeeklyWorkoutPlan({super.key});

  @override
  State<WeeklyWorkoutPlan> createState() => _WeeklyWorkoutPlanState();
}

class _WeeklyWorkoutPlanState extends State<WeeklyWorkoutPlan> {
  final _repository = WorkoutRepository.instance;

  late Future<WorkoutPlanModel?> _plan = _repository.getWorkoutPlan();
  bool _month = false;
  DateTime _selected = DateUtils.dateOnly(DateTime.now());

  WorkoutDayModel? _dayFor(WorkoutPlanModel plan, DateTime date) =>
      plan.days[DateFormat('EEEE', 'en_US').format(date)];

  static bool _isRest(WorkoutDayModel day) =>
      day.restDay || day.workout.isEmpty;

  void _open(WorkoutDayModel day) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => WorkoutDayDetails(workoutDay: day)),
  );

  Future<void> _editPreferences() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const WorkoutPlanSetup()),
    );
    if (mounted) {
      setState(() {
        _plan = _repository.getWorkoutPlan();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return WorkoutBackground(child: Scaffold(
      appBar: const TopBar('Your personalized plan'),
      bottomNavigationBar: const AppNavBar(),
      body: FutureBuilder<WorkoutPlanModel?>(
        future: _plan,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final plan = snapshot.data;
          final ready = plan != null && plan.days.isNotEmpty;
          final sessions = ready
              ? plan.days.values.where((d) => !_isRest(d)).length
              : 0;

          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
            children: [
              Text(
                _month ? 'Your month in motion.' : 'Stronger, your way.',
                style: headingStyle.copyWith(fontSize: 23),
              ),
              Text(
                ready
                    ? '$sessions workouts per week'
                    : snapshot.hasError
                    ? 'Your plan could not be loaded.'
                    : 'You have no workout plan yet.',
                style: mutedStyle,
              ),
              const SizedBox(height: 14),
              if (ready) ...[
                ChoiceGrid(
                  options: const ['Week', 'Month'],
                  selected: {_month ? 'Month' : 'Week'},
                  onTap: (v) => setState(() => _month = v == 'Month'),
                ),
                const SizedBox(height: 14),
                ...(_month ? _monthView(plan) : _weekView(plan)),
                const SizedBox(height: 14),
              ],
              OutlinedButton(
                onPressed: _editPreferences,
                child: Text(
                  ready ? 'Edit workout preferences' : 'Create my workout plan',
                ),
              ),
            ],
          );
        },
      ),
    ));
  }

  List<Widget> _weekView(WorkoutPlanModel plan) {
    final today = DateUtils.dateOnly(DateTime.now());
    final dates = [
      for (var i = 0; i < 7; i++)
        DateTime(today.year, today.month, today.day - today.weekday + 1 + i),
    ];

    return [
      Text(
        '${DateFormat('d MMM').format(dates.first)} – '
        '${DateFormat('d MMM yyyy').format(dates.last)}',
        style: headingStyle.copyWith(fontSize: 15),
      ),
      const SizedBox(height: 10),
      for (final date in dates)
        if (_dayFor(plan, date) case final day?)
          Card(
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 8),
            color: date == today
                ? AppColors.tint
                : _isRest(day)
                ? const Color(0xFFFBF0DC)
                : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: AppColors.border),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _open(day),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DateFormat('EEE d').format(date).toUpperCase(),
                      style: mutedStyle.copyWith(fontSize: 10),
                    ),
                    Text(
                      _isRest(day) ? 'Rest & recharge' : day.focus,
                      style: headingStyle.copyWith(fontSize: 15),
                    ),
                    Text(
                      _isRest(day)
                          ? (day.activity.isEmpty
                                ? 'No scheduled workout. Take it easy.'
                                : day.activity)
                          : '${day.estimatedDuration}  ·  '
                                '${day.workout.map((e) => e.exerciseName).take(3).join(', ')}',
                      style: mutedStyle,
                    ),
                    if (date == today && !_isRest(day)) ...[
                      const SizedBox(height: 10),
                      PrimaryButton(
                        'View exercises',
                        onPressed: () => _open(day),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
    ];
  }

  List<Widget> _monthView(WorkoutPlanModel plan) {
    final year = _selected.year;
    final month = _selected.month;
    final blanks = DateTime(year, month).weekday - 1;
    final count = DateUtils.getDaysInMonth(year, month);
    final day = _dayFor(plan, _selected);

    return [
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              DateFormat('MMMM yyyy').format(_selected),
              style: headingStyle.copyWith(fontSize: 15),
            ),
            const SizedBox(height: 8),
            GridView.count(
              padding: EdgeInsets.zero,
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final name in ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                  Center(child: Text(name, style: mutedStyle)),
                for (var i = 0; i < blanks; i++) const SizedBox(),
                for (var n = 1; n <= count; n++)
                  _dateCell(plan, DateTime(year, month, n)),
              ],
            ),
            const Row(
              children: [
                Icon(Icons.circle, size: 7, color: AppColors.primary),
                Text('  Workout     ', style: mutedStyle),
                Icon(Icons.circle, size: 7, color: Color(0xFFEBC579)),
                Text('  Recovery / rest', style: mutedStyle),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Text(
        DateFormat('EEEE, d MMMM').format(_selected),
        style: headingStyle.copyWith(fontSize: 16),
      ),
      if (day != null) ...[
        Text(_isRest(day) ? 'Rest day' : day.focus, style: mutedStyle),
        for (final exercise in day.workout)
          Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Expanded(child: Text(exercise.exerciseName)),
                Text(
                  '${exercise.sets} sets × '
                  '${exercise.reps.isNotEmpty ? exercise.reps : exercise.duration}',
                  style: mutedStyle,
                ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        if (day.workout.isNotEmpty) ...[
          PrimaryButton(
            'View ${day.workout.first.exerciseName} tutorial',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    ExerciseTutorialScreen(exercise: day.workout.first),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton(
          onPressed: () => _open(day),
          child: const Text('View day details'),
        ),
      ],
    ];
  }

  Widget _dateCell(WorkoutPlanModel plan, DateTime date) {
    final day = _dayFor(plan, date);
    final selected = date == _selected;

    return InkWell(
      onTap: () => setState(() => _selected = date),
      child: Container(
        margin: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${date.day}',
              style: TextStyle(
                fontSize: 12,
                color: selected ? Colors.white : AppColors.ink,
              ),
            ),
            if (day != null)
              Icon(
                Icons.circle,
                size: 5,
                color: _isRest(day)
                    ? const Color(0xFFEBC579)
                    : selected
                    ? Colors.white
                    : AppColors.primary,
              ),
          ],
        ),
      ),
    );
  }
}

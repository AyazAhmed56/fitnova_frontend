import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';
import '../utils/plan_data.dart';
import '../widgets/design.dart';
import '../workout_display/display_screen/today_workout_plan.dart';
import 'analytics.dart';
import 'charts.dart';
import 'repository.dart';
import 'sub_views.dart';
import 'widgets.dart';

/// Workout analytics. Exercises are ticked on the Today's Workout screen.
class WorkoutTab extends StatelessWidget {
  final ProgressData data;
  final Future<void> Function()? onRefresh;
  const WorkoutTab(this.data, {super.key, this.onRefresh});

  @override
  Widget build(BuildContext context) {
    return SubViews({
      'Summary': () => [_today(context), _summary()],
      'Trends': () => [_trends()],
      'Muscles': () => [_muscles()],
      'Strength': () => [_ExerciseProgress(data)],
      'History': () => [_history()],
    }, onRefresh: onRefresh);
  }

  Widget _today(BuildContext context) {
    const names = [
      'Monday', 'Tuesday', 'Wednesday', 'Thursday', //
      'Friday', 'Saturday', 'Sunday',
    ];
    final day = asMap(
      asMap(data.workoutPlan?['days'])[names[data.today.weekday - 1]],
    );
    final exercises = (day['workout'] as List?)?.length ?? 0;
    final rest = day['restDay'] == true || exercises == 0;
    final done = data.todayStats.workout;

    return Section(
      'Today',
      action: TextButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const TodayWorkoutPlan()),
        ),
        child: const Text("Open today's workout"),
      ),
      children: [
        Text(
          done != null
              ? '${done['status'] == 'completed' ? 'Completed' : 'Partly completed'}: '
                    '${done['completed_exercises']}/${done['planned_exercises']} exercises, '
                    '${done['duration_minutes'] ?? '--'} min'
              : day.isEmpty
              ? 'No workout plan is active.'
              : rest
              ? 'Rest day. Recovery is part of the plan.'
              : '${day['focus'] ?? 'Workout'}  •  $exercises exercises  •  not saved yet',
          style: mutedStyle,
        ),
      ],
    );
  }

  Widget _summary() {
    final now = WorkoutSummary.of(data.current, data.today);
    final (streak, longest) = workoutStreaks(
      data.workoutDates,
      data.restDates,
      data.today,
    );

    return Section(
      'This period',
      children: [
        Donut(
          {
            'Completed': now.completed.toDouble(),
            'Partial': now.partial.toDouble(),
            'Missed': now.missed.toDouble(),
          },
          centre: now.adherence == null
              ? 'No plan\ndata'
              : '${now.adherence!.round()}%\ndone',
        ),
        const SizedBox(height: 12),
        Stats({
          'Planned': '${now.planned}',
          'Total minutes': '${now.minutes}',
          'Avg minutes': fmt(now.averageMinutes),
          'Current streak': '$streak',
          'Longest streak': '$longest',
          'Sessions': '${now.completed + now.partial}',
        }),
      ],
    );
  }

  Widget _trends() {
    final now = WorkoutSummary.of(data.current, data.today);
    final before = WorkoutSummary.of(data.previous, data.today);
    final period = data.period;
    Map<String, dynamic>? log(DateTime d) => data.days[dayKey(d)]?.workout;

    return Section(
      'Trends',
      children: [
        Chart(
          'Minutes trained',
          chartPoints(
            period,
            (d) => numberOf(log(d)?['duration_minutes']),
            sum: true,
          ),
          unit: 'min',
        ),
        const SizedBox(height: 14),
        Chart(
          'Exercises completed',
          chartPoints(
            period,
            (d) => numberOf(log(d)?['completed_exercises']),
            sum: true,
          ),
          line: true,
        ),
        const SizedBox(height: 8),
        Text(
          'Workouts: ${change((now.completed + now.partial).toDouble(), before.isTracked ? (before.completed + before.partial).toDouble() : null)}',
          style: mutedStyle,
        ),
      ],
    );
  }

  Widget _muscles() {
    final trained = muscleFrequency(data.exercisesIn(data.period));
    final top = trained.values.fold<int>(1, (m, v) => v > m ? v : m);

    return Section(
      'Muscle groups',
      children: [
        const Text('Days each group was actually trained', style: mutedStyle),
        Radar({for (final e in trained.entries) e.key: e.value / top}),
        Stats({
          for (final e in trained.entries)
            e.key: e.value == 0 ? 'none' : '${e.value} d',
        }),
      ],
    );
  }

  Widget _history() {
    final date = DateFormat('EEE d MMM');
    final rows = <Widget>[];
    for (final day in data.current.reversed) {
      final log = day.workout;
      final status = log != null
          ? (log['status'] == 'completed' ? 'Completed' : 'Partial')
          : day.workoutPlanned
          ? (day.date == data.today ? 'Scheduled' : 'Missed')
          : day.plan?['workout_planned'] == false
          ? 'Rest day'
          : null;
      // Dates with no schedule and no session are left out.
      if (status == null) continue;
      rows.add(
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              SizedBox(
                width: 86,
                child: Text(date.format(day.date), style: mutedStyle),
              ),
              Expanded(
                child: Text(
                  '${log?['focus'] ?? ''}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              Text(
                status,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: status == 'Completed' || status == 'Partial'
                      ? AppColors.primary
                      : AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      );
      if (rows.length == 14) break;
    }

    return Section(
      'History',
      children: [
        Heatmap(data.current),
        const SizedBox(height: 10),
        if (rows.isEmpty)
          const Text('No workouts scheduled or logged yet.', style: mutedStyle)
        else
          ...rows,
      ],
    );
  }
}

/// Charts and records of one exercise chosen by the user.
class _ExerciseProgress extends StatefulWidget {
  final ProgressData data;
  const _ExerciseProgress(this.data);

  @override
  State<_ExerciseProgress> createState() => _ExerciseProgressState();
}

class _ExerciseProgressState extends State<_ExerciseProgress> {
  String? _key;
  String _metric = 'Top weight';

  static const _metrics = {
    'Top weight': ('top_weight_kg', 'kg'),
    'Total reps': ('total_reps', ''),
    'Volume': ('volume_kg', 'kg'),
    'Time': ('duration_seconds', 's'),
  };

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final e in widget.data.exercisesIn(widget.data.period))
        if (e['skipped'] != true) e,
    ];
    final names = {
      for (final r in rows) '${r['exercise_key']}': '${r['exercise_name']}',
    };

    if (names.isEmpty) {
      return const Section(
        'Strength and exercise progress',
        children: [
          Text(
            'Save a workout to see your weights, reps and personal records.',
            style: mutedStyle,
          ),
        ],
      );
    }

    final key = names.containsKey(_key) ? _key! : names.keys.first;
    final mine = [
      for (final r in rows)
        if (r['exercise_key'] == key) r,
    ];
    final best = widget.data.bests.firstWhere(
      (b) => b['exercise_key'] == key,
      orElse: () => const {},
    );
    final (column, unit) = _metrics[_metric]!;
    final last = mine.last;
    final earlier = mine.length > 1 ? mine[mine.length - 2] : null;

    return Section(
      'Strength and exercise progress',
      children: [
        DropdownButton<String>(
          value: key,
          isExpanded: true,
          items: [
            for (final n in names.entries)
              DropdownMenuItem(
                value: n.key,
                child: Text(n.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) => setState(() => _key = v),
        ),
        Stats({
          'Best weight (kg)': fmt(numberOf(best['best_weight_kg'])),
          'Best reps in a day': fmt(numberOf(best['best_reps'])),
          'Best volume (kg)': fmt(numberOf(best['best_volume_kg'])),
        }),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          children: [
            for (final name in _metrics.keys)
              ChoiceChip(
                label: Text(name, style: const TextStyle(fontSize: 11)),
                selected: name == _metric,
                onSelected: (_) => setState(() => _metric = name),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Chart(
          _metric,
          [
            for (final r in mine)
              Point(DateTime.parse('${r['log_date']}'), numberOf(r[column])),
          ],
          key: ValueKey('$key$_metric'),
          unit: unit,
          line: true,
        ),
        const SizedBox(height: 8),
        Text(
          'Latest ${last['log_date']}: ${_describe(last)}',
          style: mutedStyle,
        ),
        if (earlier != null)
          Text(
            'Previous ${earlier['log_date']}: ${_describe(earlier)}',
            style: mutedStyle,
          ),
      ],
    );
  }

  String _describe(Map<String, dynamic> row) {
    final sets = [
      for (final s in row['sets'] as List? ?? [])
        (numberOf(s['weight']) ?? 0) > 0
            ? '${s['reps']}×${fmt(numberOf(s['weight']))}kg'
            : '${s['reps']} reps',
    ];
    return sets.isEmpty
        ? '${row['duration_seconds']} seconds'
        : sets.join(', ');
  }
}

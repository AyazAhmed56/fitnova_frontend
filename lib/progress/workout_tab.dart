import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';
import '../utils/plan_data.dart';
import '../widgets/design.dart';
import '../workout_display/models/workout_day_model.dart';
import 'analytics.dart';
import 'repository.dart';
import 'widgets.dart';
import 'workout_log_screen.dart';

class WorkoutTab extends StatelessWidget {
  final ProgressData data;
  const WorkoutTab(this.data, {super.key});

  @override
  Widget build(BuildContext context) {
    final now = WorkoutSummary.of(data.current, data.today);
    final before = WorkoutSummary.of(data.previous, data.today);
    final (streak, longest) = workoutStreaks(
      data.workoutDates,
      data.restDates,
      data.today,
    );
    final period = data.period;
    Map<String, dynamic>? log(DateTime d) => data.days[dayKey(d)]?.workout;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _today(context),
        Section(
          'This period',
          children: [
            Stats({
              'Completed': '${now.completed}',
              'Partial': '${now.partial}',
              'Planned': '${now.planned}',
              'Missed': '${now.missed}',
              'Adherence': percent(now.adherence),
              'Total minutes': '${now.minutes}',
              'Avg minutes': fmt(now.averageMinutes),
              'Current streak': '$streak',
              'Longest streak': '$longest',
            }),
            const SizedBox(height: 10),
            Text(
              'Workouts: ${change((now.completed + now.partial).toDouble(), before.isTracked ? (before.completed + before.partial).toDouble() : null)}',
              style: mutedStyle,
            ),
            const SizedBox(height: 4),
            Chart(
              period.length <= 31 ? 'Workouts per day' : 'Workouts',
              chartPoints(
                period,
                (d) => log(d) == null ? null : 1,
                sum: true,
              ),
            ),
            Chart(
              'Minutes trained',
              chartPoints(
                period,
                (d) => numberOf(log(d)?['duration_minutes']),
                sum: true,
              ),
              unit: 'min',
            ),
          ],
        ),
        _muscles(),
        _ExerciseProgress(data),
        _history(),
      ],
    );
  }

  Widget _today(BuildContext context) {
    const names = [
      'Monday', 'Tuesday', 'Wednesday', 'Thursday', //
      'Friday', 'Saturday', 'Sunday',
    ];
    final name = names[data.today.weekday - 1];
    final plan = data.workoutPlan;
    final raw = asMap(asMap(plan?['days'])[name]);
    final day = raw.isEmpty
        ? null
        : WorkoutDayModel.fromMap({...raw, 'dayName': name});
    final done = data.todayStats.workout;

    return Section(
      "Today's workout",
      children: [
        Text(
          done != null
              ? '${done['status'] == 'completed' ? 'Completed' : 'Partly completed'}: '
                    '${done['completed_exercises']}/${done['planned_exercises']} exercises, '
                    '${done['duration_minutes']} min'
              : day == null
              ? 'No workout plan is active. Generate one from the Workout tab.'
              : day.restDay || day.workout.isEmpty
              ? 'Rest day. Recovery is part of the plan.'
              : '${day.focus}  •  ${day.workout.length} exercises  •  not logged yet',
          style: mutedStyle,
        ),
        if (day != null && !day.restDay && day.workout.isNotEmpty) ...[
          const SizedBox(height: 10),
          PrimaryButton(
            done == null ? 'Log this workout' : 'Log it again',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => WorkoutLogScreen(day: day)),
            ),
          ),
        ],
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
        for (final entry in trained.entries)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 78,
                  child: Text(entry.key, style: const TextStyle(fontSize: 12)),
                ),
                Expanded(
                  child: LinearProgressIndicator(
                    value: entry.value / top,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                    color: AppColors.primary,
                    backgroundColor: AppColors.tint,
                  ),
                ),
                SizedBox(
                  width: 74,
                  child: Text(
                    entry.value == 0 ? 'untrained' : '${entry.value} days',
                    textAlign: TextAlign.end,
                    style: mutedStyle,
                  ),
                ),
              ],
            ),
          ),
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
      if (rows.length == 40) break;
    }

    return Section(
      'History',
      children: [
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
            'Log a workout to see your weights, reps and personal records.',
            style: mutedStyle,
          ),
        ],
      );
    }

    final key = names.containsKey(_key) ? _key! : names.keys.first;
    final mine = [for (final r in rows) if (r['exercise_key'] == key) r];
    final best = widget.data.bests.firstWhere(
      (b) => b['exercise_key'] == key,
      orElse: () => const {},
    );

    Widget chart(String title, String column, String unit) {
      final points = [
        for (final r in mine)
          Point(
            DateTime.parse('${r['log_date']}'),
            numberOf(r[column]),
          ),
      ];
      return points.any((p) => (p.value ?? 0) > 0)
          ? Chart(title, points, unit: unit, line: true)
          : const SizedBox.shrink();
    }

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
        Text(
          'Latest ${last['log_date']}: ${_describe(last)}',
          style: mutedStyle,
        ),
        if (earlier != null)
          Text(
            'Previous ${earlier['log_date']}: ${_describe(earlier)}',
            style: mutedStyle,
          ),
        chart('Top weight', 'top_weight_kg', 'kg'),
        chart('Total reps', 'total_reps', ''),
        chart('Volume (reps × weight)', 'volume_kg', 'kg'),
        chart('Time', 'duration_seconds', 's'),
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
    return sets.isEmpty ? '${row['duration_seconds']} seconds' : sets.join(', ');
  }
}

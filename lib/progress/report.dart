import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../utils/plan_data.dart';
import '../widgets/design.dart';
import 'analytics.dart';
import 'repository.dart';
import 'widgets.dart';

/// The totals sent to the AI. No names, emails, photos or food-by-food logs.
Map<String, dynamic> reportSummary(ProgressData data, DateTime monday) {
  final week = Period(monday, addDays(monday, 6));
  final before = week.previous;

  double? round(double? v) => v == null ? null : (v * 10).round() / 10;

  Map<String, dynamic> totals(Period p) {
    final days = data.daysIn(p);
    final diet = DietSummary.of(days, data.today);
    final workout = WorkoutSummary.of(days, data.today);
    final groups = muscleFrequency(data.exercisesIn(p));
    return {
      'diet': {
        'days_logged': diet.loggedDays,
        'planned_meals': diet.plannedMeals,
        'planned_meals_eaten': diet.plannedEaten,
        'meals_skipped': diet.skipped,
        'adherence_percent': round(diet.adherence),
        'nutrition_target_percent': round(diet.achievement),
        'avg_calories': round(diet.calories),
        'avg_protein_g': round(diet.protein),
        'avg_water_ml': round(diet.water),
      },
      'workout': {
        'planned': workout.planned,
        'completed': workout.completed,
        'partial': workout.partial,
        'missed': workout.missed,
        'minutes': workout.minutes,
        'muscle_group_days': groups,
      },
      'habits': {
        'avg_sleep_hours': round(average(days.map((d) => d.sleep))),
        'avg_steps': round(average(days.map((d) => d.steps?.toDouble()))),
      },
      'score_out_of_100': round(FitnessScore.of(days, data.today).total),
    };
  }

  Map<String, double> topWeights(Period p) {
    final top = <String, double>{};
    for (final e in data.exercisesIn(p)) {
      final kg = numberOf(e['top_weight_kg']) ?? 0;
      final name = '${e['exercise_name']}';
      if (kg > (top[name] ?? 0)) top[name] = kg;
    }
    return top;
  }

  final earlier = topWeights(before);
  final weights = [
    for (final w in data.weights)
      if (!DateTime.parse('${w['log_date']}').isAfter(week.end))
        {'date': w['log_date'], 'kg': w['weight_kg']},
  ];

  return {
    'week': '${dayKey(week.start)} to ${dayKey(week.end)}',
    'goal': data.profile?.goal,
    'daily_targets': {
      for (final key in ['calories', 'protein', 'water'])
        if (data.dailyTarget[key] != null) key: data.dailyTarget[key],
    },
    'this_week': totals(week),
    'week_before': totals(before),
    'strength_top_kg': [
      for (final e in topWeights(week).entries.take(10))
        {'exercise': e.key, 'this_week': e.value, 'before': earlier[e.key]},
    ],
    'weight': {
      'recent_entries': weights.reversed.take(5).toList(),
      'target_kg': data.targetWeight,
    },
    'body_measurements': [
      for (final b in data.body.reversed.take(2))
        {
          for (final e in b.entries)
            if (e.value != null &&
                const [
                  'log_date',
                  'chest_cm',
                  'waist_cm',
                  'hips_cm',
                  'arm_cm',
                  'thigh_cm',
                  'body_fat_pct',
                ].contains(e.key))
              e.key: e.value,
        },
    ],
    'achievements': data.earned.toList(),
  };
}

/// Whether there is anything to report on.
bool hasActivity(ProgressData data, Period week) => data
    .daysIn(week)
    .any((d) => d.meals.isNotEmpty || d.workout != null || d.hasWater);

class WeeklyReportCard extends StatefulWidget {
  const WeeklyReportCard({super.key});

  @override
  State<WeeklyReportCard> createState() => _WeeklyReportCardState();
}

class _WeeklyReportCardState extends State<WeeklyReportCard> {
  /// Keeps a report on screen while the user looks at other views.
  static final _cache = <String, Map<String, dynamic>>{};

  String get _cacheKey => '${_data?.profile?.uid}:${dayKey(_monday)}';

  Map<String, dynamic>? _report;
  String? _message;
  bool _busy = false;
  late DateTime _monday;
  ProgressData? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Uses last week. A new user with nothing there gets this week so far.
  Future<void> _load() async {
    final repo = ProgressRepository.instance;
    final today = dateOnly(DateTime.now());
    final thisMonday = addDays(today, 1 - today.weekday);
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      // Enough history for last week and the week before it.
      final data = await repo.load(Period.last(21, today));
      final lastMonday = addDays(thisMonday, -7);
      _monday = hasActivity(data, Period(lastMonday, addDays(lastMonday, 6)))
          ? lastMonday
          : thisMonday;
      _data = data;
      // A finished week is written once and then reused.
      _report =
          _cache[_cacheKey] ??
          (_monday == thisMonday ? null : await repo.savedReport(_monday));
      if (!hasActivity(data, Period(_monday, addDays(_monday, 6)))) {
        _message = 'Log some meals or a workout, then come back for a report.';
        _data = null;
      }
    } catch (e) {
      _message = 'The report could not be loaded.';
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _create() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      _report = await ProgressRepository.instance.createReport(
        _monday,
        reportSummary(_data!, _monday),
      );
      _cache[_cacheKey] = _report!;
    } catch (e) {
      _message = '$e'.startsWith('TimeoutException')
          ? 'The report took too long. Please try again.'
          : '$e'.replaceFirst('Exception: ', '').split('\n').first;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final date = DateFormat('d MMM');

    return Section(
      'AI weekly report',
      children: [
        if (_data != null)
          Text(
            'Week of ${date.format(_monday)} – '
            '${date.format(addDays(_monday, 6))}',
            style: mutedStyle,
          ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(_message!, style: mutedStyle),
          ),
        if (report != null) ..._body(asMap(report)),
        const SizedBox(height: 10),
        if (_data != null || _busy)
          PrimaryButton(
            report == null ? 'Create my report' : 'Refresh report',
            busy: _busy,
            onPressed: _create,
          ),
        if (report != null)
          const Text(
            'General wellness guidance, not medical advice.',
            style: mutedStyle,
          ),
      ],
    );
  }

  List<Widget> _body(Map<String, dynamic> report) {
    const titles = {
      'summary': 'This week',
      'diet_consistency': 'Diet consistency',
      'nutrition_achievement': 'Nutrition',
      'workout_consistency': 'Workout consistency',
      'strength_improvements': 'Strength',
      'weight_trends': 'Weight and measurements',
      'achievements': 'Achievements',
      'areas_to_improve': 'Areas to improve',
      'recommendations': 'Recommendations',
      'next_week_goals': 'Goals for next week',
    };

    return [
      for (final entry in titles.entries)
        if (report[entry.key] case final value?
            when value is List ? value.isNotEmpty : '$value'.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            entry.value,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
          Text(
            value is List ? value.map((v) => '•  $v').join('\n') : '$value',
            style: const TextStyle(fontSize: 12.5, height: 1.5),
          ),
        ],
    ];
  }
}

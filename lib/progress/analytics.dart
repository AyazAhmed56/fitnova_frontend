/// Progress calculations. No Flutter or database code, so it is easy to test.
///
/// Rule used everywhere: a day with nothing logged is "unknown", never zero.
library;

import 'dart:math' as math;

/// Share of each part in the overall fitness score.
const scoreWeights = {
  'Diet consistency': 30.0,
  'Workout consistency': 30.0,
  'Nutrition achievement': 20.0,
  'Healthy habits': 20.0,
};

const sleepGoalHours = 8.0;
const stepsGoal = 8000;

const muscleGroups = ['Chest', 'Back', 'Shoulders', 'Arms', 'Legs', 'Core'];

/// Calendar date without a time, in the user's own timezone.
DateTime dateOnly(DateTime time) {
  final local = time.toLocal();
  return DateTime(local.year, local.month, local.day);
}

String dayKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// Adds calendar days; safe across daylight saving changes.
DateTime addDays(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

int daysBetween(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

double? numberOf(Object? value) {
  if (value is num) return value.toDouble();
  final match = RegExp(
    r'\d+(\.\d+)?',
  ).firstMatch('${value ?? ''}'.replaceAll(',', ''));
  return match == null ? null : double.parse(match[0]!);
}

/// Water targets are written as "3 litres", "3000 ml" or a bare number.
int? waterMl(Object? value) {
  final number = numberOf(value);
  if (number == null || number <= 0) return null;
  return (number <= 20 ? number * 1000 : number).round();
}

double? average(Iterable<double?> values) {
  final known = values.whereType<double>().toList();
  if (known.isEmpty) return null;
  return known.reduce((a, b) => a + b) / known.length;
}

/// The first and last day of a period, both included.
class Period {
  final DateTime start;
  final DateTime end;

  Period(DateTime start, DateTime end)
    : start = dateOnly(start),
      end = dateOnly(end);

  factory Period.last(int days, DateTime today) =>
      Period(addDays(dateOnly(today), 1 - days), today);

  int get length => daysBetween(start, end) + 1;

  /// The period of the same length that ends the day before this one.
  Period get previous =>
      Period(addDays(start, -length), addDays(start, -1));

  List<DateTime> get days => [
    for (var i = 0; i < length; i++) addDays(start, i),
  ];
}

/// Everything known about one date.
class DayStats {
  final DateTime date;
  Map<String, dynamic>? plan;
  final meals = <Map<String, dynamic>>[];
  Map<String, dynamic>? workout;
  int water = 0;
  bool hasWater = false;
  double? sleep;
  int? steps;

  DayStats(this.date);

  Iterable<Map<String, dynamic>> get eaten =>
      meals.where((m) => m['status'] == 'completed');

  /// Total of a nutrient, or null when nothing eaten was logged that day.
  double? total(String key) {
    if (eaten.isEmpty) return null;
    return eaten.fold<double>(0, (sum, m) => sum + (numberOf(m[key]) ?? 0));
  }

  double? target(String key) {
    final value = numberOf(plan?[key]);
    return value == null || value <= 0 ? null : value;
  }

  int get plannedMeals => (numberOf(plan?['planned_meals']) ?? 0).toInt();

  int get plannedEaten => eaten.where((m) => m['planned'] != false).length;

  int get skipped => meals.where((m) => m['status'] == 'skipped').length;

  bool get workoutPlanned => plan?['workout_planned'] == true;
}

/// Groups the raw database rows by date.
Map<String, DayStats> buildDays(
  Period period, {
  List<Map<String, dynamic>> plans = const [],
  List<Map<String, dynamic>> meals = const [],
  List<Map<String, dynamic>> water = const [],
  List<Map<String, dynamic>> workouts = const [],
  List<Map<String, dynamic>> habits = const [],
}) {
  final days = {for (final d in period.days) dayKey(d): DayStats(d)};
  DayStats? of(Map row) => days['${row['log_date']}'];

  for (final row in plans) {
    of(row)?.plan = row;
  }
  for (final row in meals) {
    of(row)?.meals.add(row);
  }
  for (final row in water) {
    final day = of(row);
    if (day == null) continue;
    day.water += (numberOf(row['amount_ml']) ?? 0).round();
    day.hasWater = true;
  }
  for (final row in workouts) {
    of(row)?.workout = row;
  }
  for (final row in habits) {
    of(row)
      ?..sleep = numberOf(row['sleep_hours'])
      ..steps = numberOf(row['steps'])?.round();
  }
  return days;
}

class DietSummary {
  final int loggedDays, completed, skipped, plannedMeals, plannedEaten;
  final double? calories, protein, carbs, fat, water;

  /// Planned meals eaten, on days where the user logged at least one meal.
  final double? adherence;

  /// How close calories and protein came to target, 0 to 100.
  final double? achievement;

  final DayStats? highest, lowest;

  const DietSummary._(
    this.loggedDays,
    this.completed,
    this.skipped,
    this.plannedMeals,
    this.plannedEaten,
    this.calories,
    this.protein,
    this.carbs,
    this.fat,
    this.water,
    this.adherence,
    this.achievement,
    this.highest,
    this.lowest,
  );

  factory DietSummary.of(Iterable<DayStats> days, DateTime today) {
    final logged = days.where((d) => d.meals.isNotEmpty).toList();
    final withFood = logged.where((d) => d.eaten.isNotEmpty).toList()
      ..sort((a, b) => a.total('calories')!.compareTo(b.total('calories')!));

    var planned = 0, eaten = 0;
    for (final day in logged) {
      if (day.plannedMeals == 0) continue;
      // Today is still running: count only what has been dealt with.
      final due = day.date == dateOnly(today)
          ? math.min(day.plannedMeals, day.plannedEaten + day.skipped)
          : day.plannedMeals;
      planned += due;
      eaten += math.min(day.plannedEaten, due);
    }

    // A half finished today would always look short, so it is left out.
    final scores = <double>[
      for (final day in withFood.where((d) => d.date != dateOnly(today)))
        ...[
          if (day.target('calories') case final t?)
            (100 - (day.total('calories')! - t).abs() / t * 100).clamp(0, 100),
          if (day.target('protein_g') case final t?)
            (day.total('protein_g')! / t * 100).clamp(0, 100),
        ].map((v) => v.toDouble()),
    ];

    return DietSummary._(
      logged.length,
      logged.fold(0, (n, d) => n + d.eaten.length),
      logged.fold(0, (n, d) => n + d.skipped),
      planned,
      eaten,
      average(withFood.map((d) => d.total('calories'))),
      average(withFood.map((d) => d.total('protein_g'))),
      average(withFood.map((d) => d.total('carbs_g'))),
      average(withFood.map((d) => d.total('fat_g'))),
      average(days.map((d) => d.hasWater ? d.water.toDouble() : null)),
      planned == 0 ? null : eaten / planned * 100,
      average(scores),
      withFood.isEmpty ? null : withFood.last,
      withFood.isEmpty ? null : withFood.first,
    );
  }
}

class WorkoutSummary {
  final int planned, completed, partial, missed, minutes;
  final double? averageMinutes;

  /// Scheduled workouts done; a partial one counts for the share finished.
  final double? adherence;

  const WorkoutSummary._(
    this.planned,
    this.completed,
    this.partial,
    this.missed,
    this.minutes,
    this.averageMinutes,
    this.adherence,
  );

  factory WorkoutSummary.of(Iterable<DayStats> days, DateTime today) {
    var planned = 0, completed = 0, partial = 0, missed = 0, minutes = 0;
    var credit = 0.0;
    final durations = <double?>[];

    for (final day in days) {
      final log = day.workout;
      // Today's session is only "due" once it has been logged.
      final due =
          day.workoutPlanned &&
          (day.date.isBefore(dateOnly(today)) || log != null);
      if (due) planned++;
      if (due && log == null) missed++;
      if (log == null) continue;

      final full = log['status'] == 'completed';
      full ? completed++ : partial++;
      final duration = numberOf(log['duration_minutes']);
      minutes += duration?.round() ?? 0;
      durations.add(duration);
      if (due) {
        final total = numberOf(log['planned_exercises']) ?? 0;
        final done = numberOf(log['completed_exercises']) ?? 0;
        credit += full ? 1 : (total > 0 ? (done / total).clamp(0, 1) : 0);
      }
    }

    return WorkoutSummary._(
      planned,
      completed,
      partial,
      missed,
      minutes,
      average(durations),
      planned == 0 ? null : credit / planned * 100,
    );
  }

  bool get isTracked => completed + partial > 0;
}

/// Current and longest run of workouts. Scheduled rest days do not break a run,
/// and today does not break it before it is over.
(int, int) workoutStreaks(
  Set<String> workoutDates,
  Set<String> restDates,
  DateTime today,
) {
  if (workoutDates.isEmpty) return (0, 0);
  final first = DateTime.parse(
    workoutDates.reduce((a, b) => a.compareTo(b) < 0 ? a : b),
  );

  var run = 0, longest = 0;
  for (var d = first; !d.isAfter(dateOnly(today)); d = addDays(d, 1)) {
    final key = dayKey(d);
    if (workoutDates.contains(key)) {
      longest = math.max(longest, ++run);
    } else if (!restDates.contains(key) && d != dateOnly(today)) {
      run = 0;
    }
  }
  return (run, longest);
}

/// Longest run of consecutive dates in the set.
int longestRun(Iterable<String> dates) {
  final sorted = dates.toSet().toList()..sort();
  var run = 0, best = 0;
  DateTime? last;
  for (final key in sorted) {
    final date = DateTime.parse(key);
    run = last != null && daysBetween(last, date) == 1 ? run + 1 : 1;
    best = math.max(best, run);
    last = date;
  }
  return best;
}

/// Water, sleep and steps against their goals, using logged values only.
double? habitScore(Iterable<DayStats> days) => average([
  average([
    for (final d in days)
      if (d.hasWater && d.target('water_ml') != null)
        (d.water / d.target('water_ml')! * 100).clamp(0, 100).toDouble(),
  ]),
  average([
    for (final d in days)
      if (d.sleep != null)
        (d.sleep! / sleepGoalHours * 100).clamp(0, 100).toDouble(),
  ]),
  average([
    for (final d in days)
      if (d.steps != null)
        (d.steps! / stepsGoal * 100).clamp(0, 100).toDouble(),
  ]),
]);

class FitnessScore {
  /// Each part from 0 to 100, or null when there is nothing to judge.
  final Map<String, double?> parts;

  const FitnessScore(this.parts);

  factory FitnessScore.of(Iterable<DayStats> days, DateTime today) {
    final diet = DietSummary.of(days, today);
    final workout = WorkoutSummary.of(days, today);
    return FitnessScore({
      'Diet consistency': diet.adherence,
      'Workout consistency': workout.isTracked ? workout.adherence : null,
      'Nutrition achievement': diet.achievement,
      'Healthy habits': habitScore(days),
    });
  }

  /// Weighted over the parts that have data.
  double? get total {
    var sum = 0.0, weight = 0.0;
    for (final part in parts.entries) {
      if (part.value == null) continue;
      sum += part.value! * scoreWeights[part.key]!;
      weight += scoreWeights[part.key]!;
    }
    return weight == 0 ? null : sum / weight;
  }
}

/// One point of a chart.
class Point {
  final DateTime date;
  final double? value;
  const Point(this.date, this.value);
}

/// Daily values for short periods, weekly or monthly groups for long ones.
List<Point> chartPoints(
  Period period,
  double? Function(DateTime day) valueOf, {
  bool sum = false,
}) {
  DateTime bucket(DateTime d) {
    if (period.length <= 31) return d;
    if (period.length <= 190) return addDays(d, 1 - d.weekday);
    return DateTime(d.year, d.month);
  }

  final groups = <DateTime, List<double>>{};
  for (final day in period.days) {
    final list = groups.putIfAbsent(bucket(day), () => []);
    final value = valueOf(day);
    if (value != null) list.add(value);
  }
  return [
    for (final group in groups.entries)
      Point(
        group.key,
        group.value.isEmpty
            ? null
            : group.value.reduce((a, b) => a + b) /
                  (sum ? 1 : group.value.length),
      ),
  ];
}

double? bmi(double? weightKg, double? heightCm) {
  if (weightKg == null || heightCm == null || heightCm < 80) return null;
  return weightKg / math.pow(heightCm / 100, 2);
}

/// The muscle group of a catalog exercise.
String muscleGroupOf(Iterable<String> bodyParts) {
  for (final raw in bodyParts) {
    final part = raw.toLowerCase();
    if (part.contains('chest')) return 'Chest';
    if (part.contains('back')) return 'Back';
    if (part.contains('shoulder')) return 'Shoulders';
    if (part.contains('arm')) return 'Arms';
    if (part.contains('leg')) return 'Legs';
    if (part.contains('waist') || part.contains('core')) return 'Core';
  }
  return 'Other';
}

/// Number of different days each muscle group was actually trained.
Map<String, int> muscleFrequency(Iterable<Map<String, dynamic>> exercises) {
  final dates = {for (final g in muscleGroups) g: <String>{}};
  for (final row in exercises) {
    if (row['skipped'] == true) continue;
    dates['${row['muscle_group']}']?.add('${row['log_date']}');
  }
  return dates.map((group, days) => MapEntry(group, days.length));
}

/// One logged set.
class SetEntry {
  final int reps;
  final double weight;
  const SetEntry(this.reps, this.weight);

  Map<String, dynamic> toJson() => {'reps': reps, 'weight': weight};
}

/// The stored summary of one exercise in a session.
Map<String, dynamic> exerciseRecord({
  required String key,
  required String name,
  required String muscleGroup,
  List<SetEntry> sets = const [],
  int durationSeconds = 0,
  bool skipped = false,
}) {
  final done = skipped
      ? const <SetEntry>[]
      : sets.where((s) => s.reps > 0).toList();
  return {
    'exercise_key': key,
    'exercise_name': name,
    'muscle_group': muscleGroup,
    'sets': [for (final s in done) s.toJson()],
    'set_count': done.length,
    'total_reps': done.fold<int>(0, (n, s) => n + s.reps),
    'top_weight_kg': done.fold<double>(0, (m, s) => math.max(m, s.weight)),
    'volume_kg': done.fold<double>(0, (n, s) => n + s.reps * s.weight),
    'duration_seconds': skipped ? 0 : durationSeconds,
    'skipped': skipped,
  };
}

/// "completed" only when every exercise was done.
({String status, int done}) sessionStatus(List<Map<String, dynamic>> records) {
  final done = records
      .where(
        (r) =>
            r['skipped'] != true &&
            ((r['set_count'] as int) > 0 ||
                (r['duration_seconds'] as int) > 0),
      )
      .length;
  return (status: done == records.length ? 'completed' : 'partial', done: done);
}

/// Achievements earned by these all-time totals.
const achievements = {
  'first_meal': ('First meal logged', 'Log one meal'),
  'full_diet_day': ('Complete diet day', 'Eat every planned meal in a day'),
  'first_workout': ('First workout', 'Finish one workout'),
  'streak_7': ('7 day consistency', 'Log activity 7 days in a row'),
  'workouts_30': ('30 workouts', 'Finish 30 workouts'),
  'first_record': ('Personal record', 'Lift more than ever before'),
  'nutrition_target': ('On target', 'Finish a day within 10% of calories'),
  'goal_weight': ('Goal reached', 'Reach your target weight'),
};

Set<String> earnedAchievements(
  Map<String, dynamic> totals, {
  double? startWeight,
  double? currentWeight,
  double? targetWeight,
}) {
  int count(String key) => (numberOf(totals[key]) ?? 0).toInt();
  final active = [for (final d in totals['active_dates'] ?? const []) '$d'];

  final reached =
      startWeight != null &&
      currentWeight != null &&
      targetWeight != null &&
      targetWeight > 0 &&
      startWeight != targetWeight &&
      (targetWeight < startWeight
          ? currentWeight <= targetWeight
          : currentWeight >= targetWeight);

  return {
    if (count('meals') > 0) 'first_meal',
    if (count('full_diet_days') > 0) 'full_diet_day',
    if (count('workouts') > 0) 'first_workout',
    if (longestRun(active) >= 7) 'streak_7',
    if (count('workouts') >= 30) 'workouts_30',
    if (count('records') > 0) 'first_record',
    if (count('nutrition_days') > 0) 'nutrition_target',
    if (reached) 'goal_weight',
  };
}

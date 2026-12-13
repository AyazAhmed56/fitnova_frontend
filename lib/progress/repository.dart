import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../ai_coach/ai_coach_service.dart';
import '../models/user_profile_model.dart';
import '../services/daily_log.dart';
import '../services/supabase_service.dart';
import '../utils/plan_data.dart';
import 'analytics.dart';

typedef Rows = List<Map<String, dynamic>>;

/// The database is missing the progress tables.
class MigrationNeeded implements Exception {}

/// Everything the progress screens show for one period.
class ProgressData {
  final Period period;
  final DateTime today;

  /// Covers the chosen period and the one before it, for comparisons.
  final Map<String, DayStats> days;
  final Rows weights, exercises, body, bests;

  /// Today's records, whatever period is chosen.
  final DayStats todayStats;
  final Rows todayWater;

  final Set<String> workoutDates, restDates;
  final Set<String> earned;
  final UserProfileModel? profile;
  final Rows todayMeals;
  final Map<String, dynamic> dailyTarget;
  final Map<String, dynamic>? workoutPlan;

  const ProgressData({
    required this.period,
    required this.today,
    required this.days,
    required this.weights,
    required this.exercises,
    required this.body,
    required this.bests,
    required this.todayStats,
    required this.todayWater,
    required this.workoutDates,
    required this.restDates,
    required this.earned,
    required this.profile,
    required this.todayMeals,
    required this.dailyTarget,
    required this.workoutPlan,
  });

  List<DayStats> daysIn(Period p) => [
    for (final d in p.days) days[dayKey(d)] ?? DayStats(d),
  ];

  List<DayStats> get current => daysIn(period);
  List<DayStats> get previous => daysIn(period.previous);

  Rows exercisesIn(Period p) => [
    for (final e in exercises)
      if (!DateTime.parse('${e['log_date']}').isBefore(p.start) &&
          !DateTime.parse('${e['log_date']}').isAfter(p.end))
        e,
  ];

  double? get targetWeight {
    final value = profile?.targetWeight ?? 0;
    return value > 0 ? value : null;
  }

  double? get startWeight =>
      weights.isEmpty ? null : numberOf(weights.first['weight_kg']);

  double? get currentWeight => weights.isEmpty
      ? ((profile?.weight ?? 0) > 0 ? profile!.weight : null)
      : numberOf(weights.last['weight_kg']);
}

class ProgressRepository {
  ProgressRepository._();
  static final instance = ProgressRepository._();

  /// Bumped after every change so open screens reload.
  static final revision = ValueNotifier<int>(0);

  SupabaseClient get _db => Supabase.instance.client;
  String get _uid => _db.auth.currentUser!.id;
  String get _today => dayKey(dateOnly(DateTime.now()));
  late final _plans = SupabaseService();

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PostgrestException catch (e) {
      if (const ['PGRST205', 'PGRST202', '42P01', '42883'].contains(e.code)) {
        throw MigrationNeeded();
      }
      rethrow;
    }
  }

  /// All matching rows, a page at a time.
  Future<Rows> _range(
    String table,
    Period? period, {
    String columns = '*',
  }) async {
    const page = 1000;
    final rows = <Map<String, dynamic>>[];
    while (true) {
      var query = _db.from(table).select(columns).eq('user_id', _uid);
      if (period != null) {
        query = query
            .gte('log_date', dayKey(period.start))
            .lte('log_date', dayKey(period.end));
      }
      final part = await query
          .order('log_date')
          .range(rows.length, rows.length + page - 1);
      rows.addAll(List<Map<String, dynamic>>.from(part));
      if (part.length < page) return rows;
    }
  }

  /// Records what the active plans schedule, so history stays correct after a
  /// plan expires or is replaced.
  Future<void> recordSchedule(
    Map<String, dynamic>? meal,
    Map<String, dynamic>? workout,
    UserProfileModel? profile,
  ) async {
    final today = dateOnly(DateTime.now());
    final rows = <String, Map<String, dynamic>>{};

    Map<String, dynamic> row(DateTime date) => rows.putIfAbsent(
      dayKey(date),
      () => {'user_id': _uid, 'log_date': dayKey(date)},
    );

    // The day a plan was made counts only while it is today: earlier meals or
    // sessions on that day were never really scheduled.
    Iterable<DateTime> since(Object? generatedAt, Duration life) sync* {
      final made = DateTime.tryParse('$generatedAt');
      if (made == null) return;
      final last = dateOnly(made.add(life));
      for (
        var d = addDays(dateOnly(made), 1);
        d.isBefore(today) && !d.isAfter(last);
        d = addDays(d, 1)
      ) {
        yield d;
      }
      if (!today.isAfter(last)) yield today;
    }

    if (meal != null) {
      final made = DateTime.tryParse('${meal['generatedAt']}')?.toLocal();
      for (final date in since(
        meal['generatedAt'],
        SupabaseService.mealPlanExpiry,
      )) {
        final index = made == null
            ? 1
            : daysBetween(dateOnly(made), date) % 2 + 1;
        final days = asMap(meal['days']);
        final day = asMap(days['Day$index'] ?? days['Day1']);
        final target = asMap(day['dailyTarget']);
        row(date).addAll({
          'calories': numberOf(target['calories']),
          'protein_g': numberOf(target['protein']),
          'carbs_g': numberOf(target['carbs']),
          'fat_g': numberOf(target['fat']),
          'water_ml': waterMl(target['water']),
          'planned_meals': mealsOf(day).length,
          'diet_plan_at': made?.toUtc().toIso8601String(),
        });
      }
    }

    if (workout != null) {
      const names = [
        'Monday', 'Tuesday', 'Wednesday', 'Thursday', //
        'Friday', 'Saturday', 'Sunday',
      ];
      final made = DateTime.tryParse('${workout['generatedAt']}');
      for (final date in since(
        workout['generatedAt'],
        SupabaseService.workoutPlanExpiry,
      )) {
        final day = asMap(asMap(workout['days'])[names[date.weekday - 1]]);
        row(date).addAll({
          'workout_planned':
              day['restDay'] != true &&
              (day['workout'] as List?)?.isNotEmpty == true,
          'workout_plan_at': made?.toUtc().toIso8601String(),
        });
      }
    }

    // A water goal still applies when no diet plan is active.
    final todayRow = row(today);
    todayRow['water_ml'] ??= waterMl(profile?.waterIntake);

    // Past days are written once. Today follows the current plan.
    // Rows sent together must have the same columns.
    final batches = <String, Rows>{};
    for (final entry in rows.entries) {
      if (entry.key == _today) continue;
      batches.putIfAbsent(entry.value.keys.join(), () => []).add(entry.value);
    }
    for (final batch in batches.values) {
      await _db
          .from('daily_plans')
          .upsert(
            batch,
            onConflict: 'user_id,log_date',
            ignoreDuplicates: true,
          );
    }
    await _db
        .from('daily_plans')
        .upsert(todayRow, onConflict: 'user_id,log_date');
  }

  /// Which plan today's record belongs to.
  Future<String?> _planToday(String column) async {
    final row = await _db
        .from('daily_plans')
        .select(column)
        .eq('user_id', _uid)
        .eq('log_date', _today)
        .maybeSingle();
    return row?[column] as String?;
  }

  Future<ProgressData> load(Period period) => _guard(() async {
    final profile = await _plans.getUserProfile(_uid);
    var meal = await _plans.getMealPlan(_uid);
    var workout = await _plans.getWorkoutPlan(_uid);
    if (meal != null && _plans.isPlanExpired(meal)) meal = null;
    if (workout != null && _plans.isPlanExpired(workout)) workout = null;
    await recordSchedule(meal, workout, profile);

    final today = dateOnly(DateTime.now());
    final both = Period(period.previous.start, period.end);
    final todayOnly = Period(today, today);

    final results = await Future.wait([
      _range('daily_plans', both),
      _range('meal_logs', both),
      _range('water_logs', both),
      _range('workout_logs', both),
      _range('habit_logs', both),
      _range('exercise_logs', both),
      _range('weight_logs', null, columns: 'id,log_date,weight_kg,created_at'),
      _range('body_logs', null),
      _range('daily_plans', todayOnly),
      _range('meal_logs', todayOnly),
      _range('water_logs', todayOnly),
      _range('workout_logs', todayOnly),
      _range('habit_logs', todayOnly),
    ]);
    final bests = List<Map<String, dynamic>>.from(
      await _db.from('exercise_bests').select(),
    );
    final totals = asMap(await _db.rpc('progress_totals'));
    final restRows = await _db
        .from('daily_plans')
        .select('log_date')
        .eq('user_id', _uid)
        .eq('workout_planned', false)
        .order('log_date', ascending: false)
        .limit(400);

    final weights = results[6]
      ..sort(
        (a, b) => '${a['log_date']} ${a['created_at']}'.compareTo(
          '${b['log_date']} ${b['created_at']}',
        ),
      );

    final day = todayOfMealPlan(meal);
    final data = ProgressData(
      period: period,
      today: today,
      days: buildDays(
        both,
        plans: results[0],
        meals: results[1],
        water: results[2],
        workouts: results[3],
        habits: results[4],
      ),
      exercises: results[5],
      weights: weights,
      body: results[7],
      bests: bests,
      todayStats: buildDays(
        todayOnly,
        plans: results[8],
        meals: results[9],
        water: results[10],
        workouts: results[11],
        habits: results[12],
      )[_today]!,
      todayWater: results[10],
      workoutDates: {for (final d in totals['workout_dates'] ?? []) '$d'},
      restDates: {for (final r in restRows) '${r['log_date']}'},
      earned: const {},
      profile: profile,
      todayMeals: mealsOf(day),
      dailyTarget: asMap(day['dailyTarget']),
      workoutPlan: workout,
    );

    final earned = earnedAchievements(
      totals,
      startWeight: data.startWeight,
      currentWeight: data.currentWeight,
      targetWeight: data.targetWeight,
    );
    if (earned.isNotEmpty) {
      await _db
          .from('user_achievements')
          .upsert(
            [
              for (final key in earned)
                {'user_id': _uid, 'achievement_key': key},
            ],
            onConflict: 'user_id,achievement_key',
            ignoreDuplicates: true,
          );
    }
    final saved = await _db
        .from('user_achievements')
        .select('achievement_key')
        .eq('user_id', _uid);

    return ProgressData(
      period: data.period,
      today: data.today,
      days: data.days,
      weights: data.weights,
      exercises: data.exercises,
      body: data.body,
      bests: data.bests,
      todayStats: data.todayStats,
      todayWater: data.todayWater,
      workoutDates: data.workoutDates,
      restDates: data.restDates,
      earned: {for (final r in saved) '${r['achievement_key']}'},
      profile: data.profile,
      todayMeals: data.todayMeals,
      dailyTarget: data.dailyTarget,
      workoutPlan: data.workoutPlan,
    );
  });

  /// Today's meal and water entries and the water goal, for the Diet screen.
  Future<({Rows meals, Rows water, double? waterTarget})> todayDiet() =>
      _guard(() async {
        final day = Period(DateTime.now(), DateTime.now());
        final results = await Future.wait([
          _range('meal_logs', day),
          _range('water_logs', day),
          _range('daily_plans', day),
        ]);
        return (
          meals: results[0],
          water: results[1],
          waterTarget: numberOf(results[2].firstOrNull?['water_ml']),
        );
      });

  /// The session already saved today, with its exercises.
  Future<(Map<String, dynamic>?, Rows)> todayWorkout() => _guard(() async {
    final day = Period(DateTime.now(), DateTime.now());
    final results = await Future.wait([
      _range('workout_logs', day),
      _range('exercise_logs', day),
    ]);
    return (results[0].firstOrNull, results[1]);
  });

  Future<void> _write(Future<dynamic> Function() action) => _guard(() async {
    await action();
    revision.value++;
  });

  // ------------------------------------------------------------ meals

  /// Records that a meal was eaten or skipped. Only an explicit tap calls this.
  Future<void> logMeal({
    required String key,
    required String type,
    required String title,
    required bool eaten,
    bool planned = true,
    double? calories,
    double? protein,
    double? carbs,
    double? fat,
  }) async {
    await _write(
      () async => _db.from('meal_logs').upsert({
        'diet_plan_at': await _planToday('diet_plan_at'),
        'user_id': _uid,
        'log_date': _today,
        'meal_key': key,
        'meal_type': type,
        'title': title,
        'status': eaten ? 'completed' : 'skipped',
        'planned': planned,
        'calories': calories,
        'protein_g': protein,
        'carbs_g': carbs,
        'fat_g': fat,
      }, onConflict: 'user_id,log_date,meal_key'),
    );
    await DailyLog.set(key, eaten);
  }

  Future<void> removeMeal(String key) async {
    await _write(
      () => _db
          .from('meal_logs')
          .delete()
          .eq('user_id', _uid)
          .eq('log_date', _today)
          .eq('meal_key', key),
    );
    await DailyLog.set(key, false);
  }

  /// Keeps the database in step with a meal ticked on the home screen.
  Future<void> mealTicked(Map<String, dynamic> meal, bool done) => done
      ? logMeal(
          key: mealId(meal),
          type: '${meal['type'] ?? 'Meal'}',
          title: '${meal['title'] ?? ''}',
          eaten: true,
          calories: numberOf(meal['calories']),
          protein: numberOf(meal['protein']),
          carbs: numberOf(meal['carbs']),
          fat: numberOf(meal['fat']),
        )
      : removeMeal(mealId(meal));

  // ------------------------------------------------------------ other logs

  Future<void> addWater(int ml) => _write(
    () => _db.from('water_logs').insert({'log_date': _today, 'amount_ml': ml}),
  );

  Future<void> removeWater(String id) =>
      _write(() => _db.from('water_logs').delete().eq('id', id));

  Future<void> addWeight(double kg) => _write(() async {
    await _db.from('weight_logs').insert({'log_date': _today, 'weight_kg': kg});
    // New plans should use the latest weight.
    await _db.from('profiles').update({'weight': kg}).eq('id', _uid);
  });

  Future<void> saveHabits({double? sleep, int? steps}) => _write(
    () => _db.from('habit_logs').upsert({
      'user_id': _uid,
      'log_date': _today,
      'sleep_hours': ?sleep,
      'steps': ?steps,
    }, onConflict: 'user_id,log_date'),
  );

  Future<void> addBody(
    Map<String, double> values, {
    Uint8List? photo,
    String extension = 'jpg',
  }) => _write(() async {
    String? path;
    if (photo != null) {
      path = '$_uid/${DateTime.now().millisecondsSinceEpoch}.$extension';
      await _db.storage.from('progress-photos').uploadBinary(path, photo);
    }
    await _db.from('body_logs').insert({
      'log_date': _today,
      ...values,
      'photo_path': ?path,
    });
  });

  /// A link that works for ten minutes; the bucket itself is private.
  Future<String> photoUrl(String path) =>
      _db.storage.from('progress-photos').createSignedUrl(path, 600);

  Future<void> saveWorkout(Map<String, dynamic> session, Rows exercises) =>
      _write(
        () async => _db.rpc(
          'save_workout',
          params: {
            'session': {
              ...session,
              'log_date': _today,
              'workout_plan_at': await _planToday('workout_plan_at'),
            },
            'exercises': exercises,
          },
        ),
      );

  /// The latest earlier result and the best ever for each exercise.
  Future<(Map<String, Map<String, dynamic>>, Map<String, Map<String, dynamic>>)>
  history(List<String> keys) => _guard(() async {
    final previous = <String, Map<String, dynamic>>{};
    final rows = await _db
        .from('exercise_logs')
        .select()
        .eq('user_id', _uid)
        .inFilter('exercise_key', keys)
        .lt('log_date', _today)
        .eq('skipped', false)
        .order('log_date', ascending: false)
        .limit(500);
    for (final row in rows) {
      previous.putIfAbsent('${row['exercise_key']}', () => row);
    }
    final bests = await _db
        .from('exercise_bests')
        .select()
        .inFilter('exercise_key', keys);
    return (previous, {for (final row in bests) '${row['exercise_key']}': row});
  });

  // ------------------------------------------------------------ AI report

  /// The saved report of the week starting [monday].
  Future<Map<String, dynamic>?> savedReport(DateTime monday) =>
      _guard(() async {
        final row = await _db
            .from('weekly_reports')
            .select('report')
            .eq('user_id', _uid)
            .eq('week_start', dayKey(monday))
            .maybeSingle();
        return row == null ? null : asMap(row['report']);
      });

  /// Sends only totals to our backend, which asks Gemini for the report.
  Future<Map<String, dynamic>> createReport(
    DateTime monday,
    Map<String, dynamic> summary,
  ) async {
    final token = _db.auth.currentSession?.accessToken ?? '';
    final response = await http
        .post(
          Uri.parse('${AiCoachService.baseUrl}/api/progress/weekly-report'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({'summary': summary}),
        )
        .timeout(const Duration(seconds: 100));

    if (response.statusCode == 404) {
      throw Exception('The report service has not been deployed yet.');
    }
    final body = asMap(jsonDecode(utf8.decode(response.bodyBytes)));
    if (response.statusCode != 200) {
      throw Exception(body['detail'] ?? 'The report is not available now.');
    }
    final report = asMap(body['report']);
    await _db.from('weekly_reports').upsert({
      'user_id': _uid,
      'week_start': dayKey(monday),
      'report': report,
    }, onConflict: 'user_id,week_start');
    return report;
  }
}

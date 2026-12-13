import 'package:fitnova/progress/analytics.dart';
import 'package:flutter_test/flutter_test.dart';

final today = DateTime(2026, 3, 10);

String ago(int days) => dayKey(addDays(today, -days));

Map<String, dynamic> plan(int days, {bool? workout}) => {
  'log_date': ago(days),
  'calories': 2000,
  'protein_g': 100,
  'water_ml': 3000,
  'planned_meals': 4,
  'workout_planned': ?workout,
};

Map<String, dynamic> meal(
  int days, {
  String status = 'completed',
  num calories = 500,
  bool planned = true,
}) => {
  'log_date': ago(days),
  'status': status,
  'planned': planned,
  'calories': calories,
  'protein_g': 25,
};

Map<String, dynamic> session(int days, {String status = 'completed'}) => {
  'log_date': ago(days),
  'status': status,
  'duration_minutes': 40,
  'planned_exercises': 8,
  'completed_exercises': status == 'completed' ? 8 : 4,
};

void main() {
  final week = Period.last(7, today);

  test('periods are inclusive and compare with the one before', () {
    expect(week.length, 7);
    expect(dayKey(week.start), '2026-03-04');
    expect(dayKey(week.previous.start), '2026-02-25');
    expect(dayKey(week.previous.end), '2026-03-03');
  });

  test('targets are read from text', () {
    expect(waterMl('3 litres'), 3000);
    expect(waterMl('2500 ml'), 2500);
    expect(waterMl('2.5-3 L'), 2500);
    expect(numberOf('1,850 kcal'), 1850);
    expect(waterMl(''), isNull);
  });

  test('a new user has no numbers, not zeros', () {
    final days = buildDays(week).values;
    final diet = DietSummary.of(days, today);
    final workout = WorkoutSummary.of(days, today);
    expect(diet.calories, isNull);
    expect(diet.adherence, isNull);
    expect(workout.adherence, isNull);
    expect(FitnessScore.of(days, today).total, isNull);
  });

  test('averages ignore days that were not logged', () {
    final days = buildDays(
      week,
      plans: [plan(1), plan(2), plan(3)],
      meals: [
        for (var i = 0; i < 4; i++) meal(1),
        meal(2),
        meal(2, status: 'skipped'),
        meal(2, planned: false, calories: 300),
      ],
    ).values;
    final diet = DietSummary.of(days, today);
    expect(diet.loggedDays, 2);
    expect(diet.calories, (2000 + 800) / 2);
    expect(diet.skipped, 1);
    // Extra food does not count as a planned meal.
    expect(diet.plannedEaten, 5);
    expect(diet.plannedMeals, 8);
    expect(diet.adherence, 62.5);
    expect(diet.highest!.total('calories'), 2000);
    expect(diet.lowest!.total('calories'), 800);
  });

  test('today is judged only on meals already dealt with', () {
    final days = buildDays(week, plans: [plan(0)], meals: [meal(0)]).values;
    final diet = DietSummary.of(days, today);
    expect(diet.adherence, 100);
    expect(diet.achievement, isNull);
  });

  test('missed, partial, rest and unscheduled days are told apart', () {
    final days = buildDays(
      week,
      plans: [
        plan(3, workout: true),
        plan(2, workout: true),
        plan(1, workout: true),
        plan(4, workout: false),
        plan(0, workout: true),
      ],
      workouts: [session(3), session(2, status: 'partial'), session(5)],
    ).values;
    final s = WorkoutSummary.of(days, today);
    expect(s.planned, 3); // today is not due yet
    expect(s.completed, 2);
    expect(s.partial, 1);
    expect(s.missed, 1);
    expect(s.minutes, 120);
    expect(s.adherence, 50); // (1 + 0.5 + 0) / 3
  });

  test('rest days keep a streak alive, missed days end it', () {
    final (current, longest) = workoutStreaks(
      {ago(6), ago(5), ago(3), ago(1)},
      {ago(4)},
      today,
    );
    expect(longest, 3);
    expect(current, 1);
    expect(workoutStreaks({}, {}, today), (0, 0));
  });

  test('score reweights parts that have no data', () {
    expect(
      const FitnessScore({
        'Diet consistency': 80,
        'Workout consistency': 40,
        'Nutrition achievement': null,
        'Healthy habits': null,
      }).total,
      60,
    );
  });

  test('water, sleep and steps make the habit score', () {
    final days = buildDays(
      week,
      plans: [plan(1)],
      water: [
        {'log_date': ago(1), 'amount_ml': 1500},
      ],
      habits: [
        {'log_date': ago(2), 'sleep_hours': 8, 'steps': null},
      ],
    ).values;
    expect(habitScore(days), 75);
  });

  test('long periods are grouped', () {
    double? one(DateTime d) => 1;
    expect(chartPoints(week, one).length, 7);
    final quarter = Period.last(91, today);
    expect(chartPoints(quarter, one).length, lessThan(15));
    expect(
      chartPoints(quarter, one, sum: true).fold<double>(
        0,
        (n, p) => n + p.value!,
      ),
      91,
    );
    expect(chartPoints(Period.last(365, today), one).length, 13);
    expect(chartPoints(week, (d) => null).first.value, isNull);
  });

  test('exercise volume and session status come from the sets', () {
    final bench = exerciseRecord(
      key: 'a',
      name: 'Bench',
      muscleGroup: 'Chest',
      sets: const [SetEntry(10, 40), SetEntry(8, 45), SetEntry(0, 50)],
    );
    expect(bench['set_count'], 2);
    expect(bench['total_reps'], 18);
    expect(bench['volume_kg'], 760);
    expect(bench['top_weight_kg'], 45);

    final skipped = exerciseRecord(
      key: 'b',
      name: 'Squat',
      muscleGroup: 'Legs',
      sets: const [SetEntry(10, 40)],
      skipped: true,
    );
    expect(skipped['set_count'], 0);
    expect(sessionStatus([bench, skipped]), (status: 'partial', done: 1));
    expect(sessionStatus([bench]), (status: 'completed', done: 1));
  });

  test('muscle groups count days that were really trained', () {
    expect(muscleGroupOf(['upper arms']), 'Arms');
    expect(muscleGroupOf(['lower legs']), 'Legs');
    expect(muscleGroupOf(['waist']), 'Core');
    final groups = muscleFrequency([
      {'muscle_group': 'Chest', 'log_date': ago(1), 'skipped': false},
      {'muscle_group': 'Chest', 'log_date': ago(1), 'skipped': false},
      {'muscle_group': 'Legs', 'log_date': ago(1), 'skipped': true},
    ]);
    expect(groups['Chest'], 1);
    expect(groups['Legs'], 0);
  });

  test('achievements come only from real records', () {
    expect(earnedAchievements({}), isEmpty);
    final earned = earnedAchievements(
      {
        'meals': 3,
        'workouts': 1,
        'records': 0,
        'active_dates': [for (var i = 0; i < 7; i++) ago(i)],
      },
      startWeight: 90,
      currentWeight: 80,
      targetWeight: 82,
    );
    expect(earned, {'first_meal', 'first_workout', 'streak_7', 'goal_weight'});
    expect(
      earnedAchievements(
        {},
        startWeight: 60,
        currentWeight: 62,
        targetWeight: 70,
      ),
      isEmpty,
    );
  });
}

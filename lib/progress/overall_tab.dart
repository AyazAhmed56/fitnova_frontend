import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';
import '../widgets/design.dart';
import '../widgets/tracker.dart';
import 'analytics.dart';
import 'diet_tab.dart' show WeightSection;
import 'charts.dart';
import 'repository.dart';
import 'sub_views.dart';
import 'report.dart';
import 'widgets.dart';

/// Body measurements the user can record: column, label and allowed range.
const _measures = {
  'chest_cm': ('Chest (cm)', 30.0, 250.0),
  'waist_cm': ('Waist (cm)', 30.0, 250.0),
  'hips_cm': ('Hips (cm)', 30.0, 250.0),
  'arm_cm': ('Arm (cm)', 10.0, 100.0),
  'thigh_cm': ('Thigh (cm)', 20.0, 150.0),
  'body_fat_pct': ('Body fat (%)', 2.0, 70.0),
};

class OverallTab extends StatelessWidget {
  final ProgressData data;
  final Future<void> Function()? onRefresh;
  const OverallTab(this.data, {super.key, this.onRefresh});

  @override
  Widget build(BuildContext context) {
    return SubViews({
      'Score': () => [_score()],
      'Summary': () => [_summary()],
      'Body': () => [_Body(data), WeightSection(data)],
      'Habits': () => [_habits(context), _achievements()],
      'AI report': () => [const WeeklyReportCard()],
    }, onRefresh: onRefresh);
  }

  Widget _score() {
    final score = FitnessScore.of(data.current, data.today);
    final before = FitnessScore.of(data.previous, data.today);
    final total = score.total;

    return Section(
      'Fitness score',
      children: [
        Row(
          children: [
            ProgressRing(
              value: (total ?? 0) / 100,
              label: total == null ? '--' : '${total.round()}\n/ 100',
              size: 92,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                total == null
                    ? 'Log meals, workouts, water or sleep to get a score.'
                    : change(total, before.total, 'points'),
                style: mutedStyle,
              ),
            ),
          ],
        ),
        Radar({
          'Diet': (score.parts['Diet consistency'] ?? 0) / 100,
          'Workout': (score.parts['Workout consistency'] ?? 0) / 100,
          'Nutrition': (score.parts['Nutrition achievement'] ?? 0) / 100,
          'Habits': (score.parts['Healthy habits'] ?? 0) / 100,
        }),
        for (final part in score.parts.entries)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${part.key} (${scoreWeights[part.key]!.round()}%)',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                Text(
                  part.value == null ? 'No data' : percent(part.value),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        const ExpansionTile(
          tilePadding: EdgeInsets.zero,
          shape: Border(),
          title: Text('How is this worked out?', style: mutedStyle),
          children: [
            Text(
              'Each part is scored 0–100 from what you logged and weighted as '
              'shown. A part with no data is left out instead of counting as '
              'zero. Diet consistency is planned meals eaten; workout '
              'consistency is scheduled sessions done; nutrition is how close '
              'calories and protein were to target; habits are water, sleep '
              'and steps. Body weight does not affect the score.',
              style: mutedStyle,
            ),
          ],
        ),
      ],
    );
  }

  Widget _summary() {
    final diet = DietSummary.of(data.current, data.today);
    final oldDiet = DietSummary.of(data.previous, data.today);
    final workout = WorkoutSummary.of(data.current, data.today);
    final oldWorkout = WorkoutSummary.of(data.previous, data.today);
    final period = data.period;
    DayStats day(DateTime d) => data.days[dayKey(d)] ?? DayStats(d);

    return Section(
      'Period summary',
      children: [
        Stats({
          'Workouts done': '${workout.completed + workout.partial}',
          'Workout adherence': percent(workout.adherence),
          'Diet adherence': percent(diet.adherence),
          'Nutrition target': percent(diet.achievement),
          'Avg calories': fmt(diet.calories),
          'Avg water (ml)': fmt(diet.water),
        }),
        const SizedBox(height: 8),
        Text(
          'Diet: ${change(diet.adherence, oldDiet.adherence, 'points')}',
          style: mutedStyle,
        ),
        Text(
          'Workouts: ${change(workout.adherence, oldWorkout.adherence, 'points')}',
          style: mutedStyle,
        ),
        const SizedBox(height: 10),
        Heatmap(data.current),
        const SizedBox(height: 10),
        Chart(
          'Daily score',
          chartPoints(
            period,
            (d) => FitnessScore.of([day(d)], data.today).total,
          ),
          line: true,
        ),
      ],
    );
  }

  Widget _habits(BuildContext context) {
    final today = data.todayStats;
    final days = data.current;
    final sleep = average(days.map((d) => d.sleep));
    final steps = average(days.map((d) => d.steps?.toDouble()));
    final water = average(
      days.map((d) => d.hasWater ? d.water.toDouble() : null),
    );
    int count(bool Function(DayStats) test) => days.where(test).length;

    return Section(
      'Healthy habits',
      action: TextButton.icon(
        onPressed: () async {
          final v = await askNumbers(context, 'Today\'s habits', {
            'sleep': (
              label: 'Sleep last night (hours)',
              min: 0,
              max: 24,
              initial: today.sleep,
            ),
            'steps': (
              label: 'Steps today',
              min: 0,
              max: 100000,
              initial: today.steps?.toDouble(),
            ),
          });
          if (v == null || v.isEmpty || !context.mounted) return;
          await attempt(
            context,
            () => ProgressRepository.instance.saveHabits(
              sleep: v['sleep'],
              steps: v['steps']?.round(),
            ),
          );
        },
        icon: const Icon(Icons.edit, size: 16),
        label: const Text('Log'),
      ),
      children: [
        Stats({
          'Avg sleep h (manual)': fmt(sleep),
          'Avg steps (manual)': fmt(steps),
          'Avg water ml (water log)': fmt(water),
          'Workout days (auto)': '${count((d) => d.workout != null)}',
          'Meal days (auto)': '${count((d) => d.meals.isNotEmpty)}',
        }),
        const SizedBox(height: 8),
        Text(
          'Goals used: ${sleepGoalHours.round()} h sleep, $stepsGoal steps. '
          'Sleep and steps are typed in by you; the app does not read them '
          'from your phone.',
          style: mutedStyle,
        ),
      ],
    );
  }

  Widget _achievements() {
    return Section(
      'Achievements',
      children: [
        for (final entry in achievements.entries)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Icon(
                  data.earned.contains(entry.key)
                      ? Icons.emoji_events
                      : Icons.lock_outline,
                  size: 20,
                  color: data.earned.contains(entry.key)
                      ? AppColors.accent
                      : AppColors.border,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.value.$1,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(entry.value.$2, style: mutedStyle),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// BMI, measurements and private progress photos.
class _Body extends StatefulWidget {
  final ProgressData data;
  const _Body(this.data);

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  String _measure = 'waist_cm';
  bool _uploading = false;

  Future<void> _addPhoto() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1400,
      imageQuality: 85,
    );
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() => _uploading = true);
    final png = file.name.toLowerCase().endsWith('.png');
    await attempt(
      context,
      () => ProgressRepository.instance.addBody(
        const {},
        photo: bytes,
        extension: png ? 'png' : 'jpg',
      ),
    );
    if (mounted) setState(() => _uploading = false);
  }

  Future<void> _addMeasurements() async {
    final latest = <String, double?>{
      for (final key in _measures.keys) key: _latest(key),
    };
    final values = await askNumbers(context, 'Measurements', {
      for (final m in _measures.entries)
        m.key: (
          label: m.value.$1,
          min: m.value.$2,
          max: m.value.$3,
          initial: latest[m.key],
        ),
    });
    if (values == null || values.isEmpty || !mounted) return;
    await attempt(context, () => ProgressRepository.instance.addBody(values));
  }

  double? _latest(String key) {
    for (final row in widget.data.body.reversed) {
      if (numberOf(row[key]) case final v?) return v;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final height = data.profile?.height;
    final now = bmi(data.currentWeight, height);
    final start = bmi(data.startWeight, height);

    List<Point> series(
      double? Function(Map<String, dynamic>) value,
      List<Map<String, dynamic>> rows,
    ) {
      // The last entry of each day.
      final byDay = <String, double>{
        for (final row in rows)
          if (value(row) case final v?) '${row['log_date']}': v,
      };
      return [
        for (final e in byDay.entries) Point(DateTime.parse(e.key), e.value),
      ];
    }

    final bmiPoints = series(
      (r) => bmi(numberOf(r['weight_kg']), height),
      data.weights,
    );
    final measured = series((r) => numberOf(r[_measure]), data.body);
    final photos = [
      for (final row in data.body)
        if (row['photo_path'] != null) row,
    ];

    return Section(
      'Body transformation',
      action: TextButton.icon(
        onPressed: _addMeasurements,
        icon: const Icon(Icons.straighten, size: 16),
        label: const Text('Measure'),
      ),
      children: [
        Stats({
          'BMI now': fmt(now),
          'BMI at start': fmt(start),
          for (final m in _measures.entries) m.value.$1: fmt(_latest(m.key)),
        }),
        if (bmiPoints.length > 1) Chart('BMI trend', bmiPoints, line: true),
        const SizedBox(height: 6),
        DropdownButton<String>(
          value: _measure,
          isExpanded: true,
          items: [
            for (final m in _measures.entries)
              DropdownMenuItem(value: m.key, child: Text(m.value.$1)),
          ],
          onChanged: (v) => setState(() => _measure = v!),
        ),
        if (measured.isEmpty)
          const Text('No measurements logged yet.', style: mutedStyle)
        else
          Chart(_measures[_measure]!.$1, measured, line: true),
        const SizedBox(height: 8),
        if (photos.isNotEmpty)
          Row(
            children: [
              Expanded(child: _Photo('Before', photos.first)),
              const SizedBox(width: 8),
              Expanded(
                child: photos.length > 1
                    ? _Photo('Latest', photos.last)
                    : const Text(
                        'Add another photo later to compare.',
                        style: mutedStyle,
                      ),
              ),
            ],
          ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: _uploading ? null : _addPhoto,
          icon: const Icon(Icons.add_a_photo_outlined, size: 18),
          label: Text(_uploading ? 'Uploading…' : 'Add progress photo'),
        ),
        const Text(
          'Photos are optional and stored privately. Only you can open them.',
          style: mutedStyle,
        ),
      ],
    );
  }
}

class _Photo extends StatefulWidget {
  final String label;
  final Map<String, dynamic> row;
  const _Photo(this.label, this.row);

  @override
  State<_Photo> createState() => _PhotoState();
}

class _PhotoState extends State<_Photo> {
  late Future<String> _url = _sign();

  Future<String> _sign() =>
      ProgressRepository.instance.photoUrl('${widget.row['photo_path']}');

  @override
  void didUpdateWidget(_Photo old) {
    super.didUpdateWidget(old);
    if (old.row['photo_path'] != widget.row['photo_path']) _url = _sign();
  }

  @override
  Widget build(BuildContext context) {
    final date = DateFormat(
      'd MMM yyyy',
    ).format(DateTime.parse('${widget.row['log_date']}'));
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            height: 170,
            width: double.infinity,
            child: FutureBuilder<String>(
              future: _url,
              builder: (_, snapshot) =>
                  Photo(snapshot.data, icon: Icons.photo_outlined),
            ),
          ),
        ),
        Text('${widget.label} • $date', style: mutedStyle),
      ],
    );
  }
}

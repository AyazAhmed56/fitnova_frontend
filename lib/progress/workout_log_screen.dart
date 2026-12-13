import 'package:flutter/material.dart';

import '../theme/app_background.dart';
import '../theme/app_theme.dart';
import '../widgets/design.dart';
import '../widgets/tracker.dart';
import '../workout_display/models/exercise_model.dart';
import '../workout_display/models/workout_day_model.dart';
import '../workout_display/services/exercise_catalog_service.dart';
import 'analytics.dart';
import 'repository.dart';
import 'widgets.dart';

/// Records what was actually done. Nothing is saved until the user confirms.
class WorkoutLogScreen extends StatefulWidget {
  final WorkoutDayModel day;
  const WorkoutLogScreen({super.key, required this.day});

  @override
  State<WorkoutLogScreen> createState() => _WorkoutLogScreenState();
}

/// One exercise being filled in.
class _Entry {
  final ExerciseModel exercise;
  final bool timed;
  final List<(TextEditingController, TextEditingController)> sets = [];
  final seconds = TextEditingController();
  bool skipped = false;
  String muscleGroup = 'Other';
  late String key;
  late String name;

  _Entry(this.exercise)
    : timed =
          numberOf(exercise.reps) == null &&
          numberOf(exercise.duration) != null {
    name = exercise.exerciseName;
    final id = exercise.exerciseDbId?.trim() ?? '';
    key = id.isNotEmpty
        ? id
        : ExerciseCatalogService.normalizeExerciseName(name);
    if (!timed) {
      final count = (numberOf(exercise.sets) ?? 3).round().clamp(1, 10);
      for (var i = 0; i < count; i++) {
        addSet();
      }
    }
  }

  void addSet() =>
      sets.add((TextEditingController(), TextEditingController()));

  List<SetEntry> get entries => [
    for (final (reps, weight) in sets)
      SetEntry(
        int.tryParse(reps.text.trim()) ?? 0,
        double.tryParse(weight.text.trim()) ?? 0,
      ),
  ];

  void dispose() {
    for (final (a, b) in sets) {
      a.dispose();
      b.dispose();
    }
    seconds.dispose();
  }
}

class _WorkoutLogScreenState extends State<WorkoutLogScreen> {
  final _opened = DateTime.now();
  final _form = GlobalKey<FormState>();
  final _minutes = TextEditingController();
  late final _entries = [for (final e in widget.day.workout) _Entry(e)];
  Map<String, Map<String, dynamic>> _previous = {};
  Map<String, Map<String, dynamic>> _bests = {};
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _minutes.dispose();
    for (final e in _entries) {
      e.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    await Future.wait(_entries.map(_identify));
    try {
      final (previous, bests) = await ProgressRepository.instance.history([
        for (final e in _entries) e.key,
      ]);
      _previous = previous;
      _bests = bests;
    } catch (e) {
      debugPrint('Exercise history unavailable: $e');
    }
    if (mounted) setState(() => _loading = false);
  }

  /// Finds the catalog exercise for its permanent ID and muscle group.
  Future<void> _identify(_Entry entry) async {
    final catalog = ExerciseCatalogService.instance;
    final exercise = entry.exercise;
    var parts = exercise.bodyParts;
    try {
      final id = exercise.exerciseDbId?.trim() ?? '';
      final match =
          (id.isEmpty ? null : await catalog.findByExerciseDbId(id)) ??
          await catalog.findByName(entry.name) ??
          await catalog.findBestMatch(entry.name);
      if (match != null) {
        entry.key = match.exerciseDbId;
        entry.name = match.exerciseName;
        parts = match.bodyParts;
      }
    } catch (e) {
      debugPrint('Catalog lookup failed: $e');
    }
    entry.muscleGroup = muscleGroupOf(
      parts.isNotEmpty ? parts : [exercise.muscleGroup],
    );
  }

  List<Map<String, dynamic>> _records() => [
    for (final e in _entries)
      exerciseRecord(
        key: e.key,
        name: e.name,
        muscleGroup: e.muscleGroup,
        sets: e.timed ? const [] : e.entries,
        durationSeconds: e.timed
            ? int.tryParse(e.seconds.text.trim()) ?? 0
            : 0,
        skipped: e.skipped,
      ),
  ];

  Future<void> _finish() async {
    if (!_form.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Check the highlighted values.')),
      );
      return;
    }
    final records = _records();
    final result = sessionStatus(records);
    if (result.done == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter reps or time for at least one exercise.'),
        ),
      );
      return;
    }

    final minutes =
        int.tryParse(_minutes.text.trim()) ??
        DateTime.now().difference(_opened).inMinutes.clamp(0, 600);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Finish workout?', style: TextStyle(fontSize: 17)),
        content: Text(
          '${result.done} of ${records.length} exercises done, '
          '$minutes minutes.\n\nIt will be saved as '
          '${result.status == 'completed' ? 'completed' : 'partially completed'}.'
          ' Saving again today replaces this session.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);
    final records2 = records;
    final saved = await attempt(
      context,
      () => ProgressRepository.instance.saveWorkout({
        'day_name': widget.day.dayName,
        'focus': widget.day.focus,
        'status': result.status,
        'duration_minutes': minutes,
        'planned_exercises': records.length,
        'completed_exercises': result.done,
      }, records2),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Workout saved to your progress.')),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return WorkoutBackground(
      child: Scaffold(
        appBar: AppBar(title: Text('Log ${widget.day.dayName}')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text(
                      'Enter only what you actually did. Leave weight empty '
                      'for bodyweight moves. Warm-up and stretching are not '
                      'recorded.',
                      style: mutedStyle,
                    ),
                    const SizedBox(height: 10),
                    for (final entry in _entries) _card(entry),
                    TextFormField(
                      controller: _minutes,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Duration in minutes',
                        helperText:
                            'Leave empty to use the time on this screen',
                      ),
                      validator: (v) => _check(v, 600),
                    ),
                    const SizedBox(height: 16),
                    PrimaryButton(
                      'Finish workout',
                      busy: _saving,
                      onPressed: _finish,
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
      ),
    );
  }

  String? _check(String? text, num max) {
    if (text == null || text.trim().isEmpty) return null;
    final value = double.tryParse(text.trim());
    return value == null || value < 0 || value > max ? '0–${max.round()}' : null;
  }

  Widget _field(
    TextEditingController controller,
    String label,
    num max, {
    bool decimal = false,
  }) => TextFormField(
    controller: controller,
    keyboardType: TextInputType.numberWithOptions(decimal: decimal),
    decoration: InputDecoration(labelText: label, isDense: true),
    validator: (v) {
      if (!decimal && (v?.contains('.') ?? false)) return 'Whole number';
      return _check(v, max);
    },
  );

  Widget _card(_Entry entry) {
    final exercise = entry.exercise;
    final previous = _previous[entry.key];
    final best = _bests[entry.key];

    String describe(Map<String, dynamic> row, String prefix) {
      final weight = numberOf(row['${prefix}weight_kg']) ?? 0;
      final reps = numberOf(row['${prefix}reps']) ?? 0;
      final seconds = numberOf(row['${prefix}seconds']) ?? 0;
      if (weight > 0) return '${fmt(weight)} kg';
      if (reps > 0) return '${fmt(reps)} reps';
      return '${fmt(seconds)} s';
    }

    final history = [
      'Plan: ${entry.timed ? exercise.duration : '${exercise.sets} × ${exercise.reps}'}',
      if (previous != null)
        'Last (${previous['log_date']}): ${previous['set_count']} sets, '
            '${(numberOf(previous['top_weight_kg']) ?? 0) > 0 ? '${fmt(numberOf(previous['top_weight_kg']))} kg top' : '${previous['total_reps']} reps'}',
      if (best != null)
        'Best: ${describe({'best_weight_kg': best['best_weight_kg'], 'best_reps': best['best_reps'], 'best_seconds': best['best_duration_seconds']}, 'best_')}',
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    entry.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
                const Text('Skip', style: mutedStyle),
                Checkbox(
                  value: entry.skipped,
                  onChanged: (v) => setState(() => entry.skipped = v!),
                ),
              ],
            ),
            Text(
              '${entry.muscleGroup}  •  ${history.join('  •  ')}',
              style: mutedStyle,
            ),
            if (!entry.skipped && entry.timed)
              _field(entry.seconds, 'Seconds done', 36000)
            else if (!entry.skipped) ...[
              for (final (i, (reps, weight)) in entry.sets.indexed)
                Row(
                  children: [
                    SizedBox(
                      width: 44,
                      child: Text('Set ${i + 1}', style: mutedStyle),
                    ),
                    Expanded(child: _field(reps, 'Reps', 1000)),
                    const SizedBox(width: 10),
                    Expanded(child: _field(weight, 'kg', 1000, decimal: true)),
                  ],
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(entry.addSet),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add set'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../services/daily_log.dart';
import '../theme/app_theme.dart';
import '../widgets/design.dart';
import '../widgets/tracker.dart';
import '../workout_display/models/exercise_model.dart';
import '../workout_display/models/workout_day_model.dart';
import '../workout_display/services/exercise_catalog_service.dart';
import 'analytics.dart';
import 'repository.dart';
import 'widgets.dart';

/// Tick off today's exercises. Ticks are remembered on the device; the session
/// joins the progress history when the user saves it.
class TodayWorkoutLog extends StatefulWidget {
  final WorkoutDayModel day;
  const TodayWorkoutLog({super.key, required this.day});

  @override
  State<TodayWorkoutLog> createState() => _TodayWorkoutLogState();
}

/// One exercise and what will be recorded for it.
class _Entry {
  final ExerciseModel exercise;
  final bool timed;
  final List<(TextEditingController, TextEditingController)> sets = [];
  final seconds = TextEditingController();
  bool open = false;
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
    // Start from the planned values; they are shown and can be changed.
    if (timed) {
      final value = numberOf(exercise.duration)!;
      final minutes = exercise.duration.toLowerCase().contains('min');
      seconds.text = fmt(minutes ? value * 60 : value);
    } else {
      final count = (numberOf(exercise.sets) ?? 3).round().clamp(1, 10);
      for (var i = 0; i < count; i++) {
        addSet(fmt(numberOf(exercise.reps) ?? 10));
      }
    }
  }

  /// Matches the tick used on the Home screen.
  String get tickId => 'ex:${exercise.exerciseName}';

  void addSet([String reps = '', String weight = '']) => sets.add((
    TextEditingController(text: reps),
    TextEditingController(text: weight),
  ));

  List<SetEntry> get entries => [
    for (final (reps, weight) in sets)
      SetEntry(
        int.tryParse(reps.text.trim()) ?? 0,
        double.tryParse(weight.text.trim()) ?? 0,
      ),
  ];

  String get summary {
    if (timed) return '${seconds.text} seconds';
    final reps = {for (final s in entries) s.reps}.join('/');
    final top = entries.fold<double>(0, (m, s) => s.weight > m ? s.weight : m);
    return '${sets.length} × $reps reps'
        '${top > 0 ? '  •  ${fmt(top)} kg' : ''}';
  }

  void dispose() {
    for (final (a, b) in sets) {
      a.dispose();
      b.dispose();
    }
    seconds.dispose();
  }
}

class _TodayWorkoutLogState extends State<TodayWorkoutLog> {
  late final _entries = [for (final e in widget.day.workout) _Entry(e)];
  Map<String, dynamic>? _saved;
  bool _saving = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final e in _entries) {
      e.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    await DailyLog.load();
    if (mounted) setState(() {});
    await Future.wait(_entries.map(_identify));
    try {
      final repo = ProgressRepository.instance;
      final (previous, _) = await repo.history([
        for (final e in _entries) e.key,
      ]);
      final (session, rows) = await repo.todayWorkout();
      final today = {for (final r in rows) '${r['exercise_key']}': r};
      _saved = session;
      for (final entry in _entries) {
        final mine = today[entry.key];
        // The weight used last time saves typing it again.
        final last = numberOf(previous[entry.key]?['top_weight_kg']) ?? 0;
        if (mine != null && mine['skipped'] != true) {
          _fill(entry, mine);
          await DailyLog.set(entry.tickId, true);
        } else if (last > 0) {
          for (final (_, weight) in entry.sets) {
            weight.text = fmt(last);
          }
        }
      }
    } catch (e) {
      debugPrint('Workout history unavailable: $e');
    }
    if (mounted) setState(() => _ready = true);
  }

  /// Puts back what was saved earlier today.
  void _fill(_Entry entry, Map<String, dynamic> row) {
    if (entry.timed) {
      entry.seconds.text = '${row['duration_seconds']}';
      return;
    }
    final saved = row['sets'] as List? ?? [];
    if (saved.isEmpty) return;
    while (entry.sets.length < saved.length) {
      entry.addSet();
    }
    while (entry.sets.length > saved.length) {
      final (a, b) = entry.sets.removeLast();
      a.dispose();
      b.dispose();
    }
    for (final (i, set) in saved.indexed) {
      final weight = numberOf(set['weight']) ?? 0;
      entry.sets[i].$1.text = '${set['reps']}';
      entry.sets[i].$2.text = weight > 0 ? fmt(weight) : '';
    }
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

  Future<void> _save() async {
    final records = [
      for (final e in _entries)
        exerciseRecord(
          key: e.key,
          name: e.name,
          muscleGroup: e.muscleGroup,
          sets: e.timed ? const [] : e.entries,
          durationSeconds: e.timed
              ? int.tryParse(e.seconds.text.trim()) ?? 0
              : 0,
          skipped: !DailyLog.done.value.contains(e.tickId),
        ),
    ];
    final result = sessionStatus(records);
    if (result.done == 0) return;

    final answer = await askNumbers(context, 'How long did you train?', {
      'min': (
        label: 'Minutes',
        min: 1,
        max: 600,
        initial:
            numberOf(_saved?['duration_minutes']) ??
            numberOf(widget.day.estimatedDuration),
      ),
    });
    if (answer == null || !mounted) return;

    setState(() => _saving = true);
    final session = {
      'day_name': widget.day.dayName,
      'focus': widget.day.focus,
      'status': result.status,
      'duration_minutes': answer['min']?.round(),
      'planned_exercises': records.length,
      'completed_exercises': result.done,
    };
    final ok = await attempt(
      context,
      () => ProgressRepository.instance.saveWorkout(session, records),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (ok) _saved = session;
    });
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saved. See it under Progress.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Set<String>>(
      valueListenable: DailyLog.done,
      builder: (context, ticked, _) {
        final done = _entries.where((e) => ticked.contains(e.tickId)).length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    "Today's exercises",
                    style: headingStyle.copyWith(fontSize: 19),
                  ),
                ),
                Text(
                  '$done / ${_entries.length}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            TweenAnimationBuilder<double>(
              tween: Tween(end: _entries.isEmpty ? 0 : done / _entries.length),
              duration: const Duration(milliseconds: 350),
              builder: (_, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 7,
                borderRadius: BorderRadius.circular(4),
                color: AppColors.primary,
                backgroundColor: AppColors.tint,
              ),
            ),
            const SizedBox(height: 10),
            for (final entry in _entries)
              _card(entry, ticked.contains(entry.tickId)),
            if (_saved != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Saved today as '
                  '${_saved!['status'] == 'completed' ? 'completed' : 'partly completed'}. '
                  'Save again after any change.',
                  style: mutedStyle,
                ),
              ),
            PrimaryButton(
              done == 0
                  ? 'Tick the exercises you do'
                  : _saved == null
                  ? 'Finish and save workout'
                  : 'Update saved workout',
              busy: _saving || !_ready,
              onPressed: _save,
            ),
          ],
        );
      },
    );
  }

  Widget _card(_Entry entry, bool ticked) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SoftCard(
        color: ticked ? AppColors.tint : Colors.white,
        padding: const EdgeInsets.fromLTRB(4, 6, 10, 6),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 250),
          alignment: Alignment.topCenter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: ticked ? 'Undo' : 'I did this',
                    icon: Icon(
                      ticked
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      size: 28,
                      color: AppColors.primary,
                    ),
                    onPressed: () => DailyLog.toggle(entry.tickId),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.exercise.exerciseName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(entry.summary, style: mutedStyle),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Change reps or weight',
                    icon: Icon(
                      entry.open ? Icons.expand_less : Icons.tune,
                      size: 20,
                    ),
                    onPressed: () => setState(() => entry.open = !entry.open),
                  ),
                ],
              ),
              if (entry.open)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 0, 4),
                  child: _editor(entry),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _editor(_Entry entry) {
    Widget field(TextEditingController c, String label) => TextField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label, isDense: true),
      onChanged: (_) => setState(() {}),
    );

    if (entry.timed) return field(entry.seconds, 'Seconds done');
    return Column(
      children: [
        for (final (i, (reps, weight)) in entry.sets.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  child: Text('Set ${i + 1}', style: mutedStyle),
                ),
                Expanded(child: field(reps, 'Reps')),
                const SizedBox(width: 8),
                Expanded(child: field(weight, 'kg')),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(
              () => entry.addSet(
                entry.sets.last.$1.text,
                entry.sets.last.$2.text,
              ),
            ),
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Add set'),
          ),
        ),
      ],
    );
  }
}

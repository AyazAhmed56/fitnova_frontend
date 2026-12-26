import '../theme/app_background.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/supabase_service.dart';
import '../widgets/design.dart';
import '../widgets/generating_screen.dart';
import '../widgets/question_flow.dart';

/// Two-step workout questions, then plan generation.
///
/// Aim, muscles and session length only guide this generation. The saved goal
/// is left alone, because changing it would erase its targets.
class WorkoutPlanSetup extends StatefulWidget {
  const WorkoutPlanSetup({super.key});

  @override
  State<WorkoutPlanSetup> createState() => _WorkoutPlanSetupState();
}

class _WorkoutPlanSetupState extends State<WorkoutPlanSetup> {
  final _service = SupabaseService();
  final _wakeUp = TextEditingController();

  String _aim = 'Build strength';
  String _area = 'Full body';
  final Set<String> _muscles = {};
  String _level = 'Beginner';
  String _place = 'At home';
  final Set<String> _equipment = {'No equipment'};
  String _length = '60 min';
  String _days = '3 days';
  int _step = 1;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _wakeUp.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final uid = Supabase.instance.client.auth.currentUser!.id;
      final profile = await _service.getUserProfile(uid);
      if (profile != null) {
        if (profile.fitnessLevel.isNotEmpty) _level = profile.fitnessLevel;
        if (profile.workoutDays > 0) _days = '${profile.workoutDays} days';
        _wakeUp.text = profile.wakeUp;
      }
    } catch (e) {
      debugPrint('Workout setup load error: $e');
    }
    if (mounted) setState(() => _loading = false);
  }

  void _toggleEquipment(String value) {
    setState(() {
      if (value == 'No equipment') {
        _equipment
          ..clear()
          ..add(value);
      } else {
        _equipment.remove('No equipment');
        if (!_equipment.remove(value)) _equipment.add(value);
        if (_equipment.isEmpty) _equipment.add('No equipment');
      }
    });
  }

  Future<void> _generate() async {
    setState(() => _busy = true);
    final uid = Supabase.instance.client.auth.currentUser!.id;
    final result = await runWithGame(
      context,
      kind: 'workout',
      task: () async {
        await _service.updateProfileFields(uid, {
          'fitness_level': _level,
          'workout_prefer': _place,
          'equipment_prefer': _equipment.join(', '),
          'wake_up': _wakeUp.text.trim(),
        });
        await _service.updateCurrentGoalWorkoutDays(
          profileId: uid,
          workoutDays: int.parse(_days.split(' ').first),
        );
        await _service.generateAndSaveWorkoutPlan(
          uid,
          request:
              'Main aim: $_aim. Primary focus area: $_area. '
              'Muscles to prioritise: '
              '${_muscles.isEmpty ? 'no preference' : _muscles.join(', ')}. '
              'Time available per session: $_length.',
        );
      },
    );
    if (!mounted) return;
    if (result == true) {
      Navigator.pop(context, true);
      return;
    }
    debugPrint('Workout generation error: $result');
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Could not create your workout plan. Check that your goal is set, '
          'then try again.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const WorkoutBackground(
        child: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    void toggle(Set<String> set, String v) => setState(() {
      if (!set.remove(v)) set.add(v);
    });

    return QuestionFlow(
      workout: true,
      label: 'Workout plan setup',
      finishLabel: 'Generate my workout',
      busy: _busy,
      onFinish: _generate,
      steps: [
        QStep.single(
          title: "What's your main goal?",
          options: const [
            'Build strength',
            'Improve fitness',
            'Lose fat',
            'Move more',
          ],
          value: _aim,
          onPick: (v) => setState(() => _aim = v),
        ),
        QStep.single(
          title: 'Which area to focus on?',
          hint: 'Choose your primary focus.',
          options: const ['Full body', 'Upper body', 'Lower body', 'Core'],
          value: _area,
          onPick: (v) => setState(() => _area = v),
        ),
        QStep.multi(
          title: 'Muscles to prioritise?',
          hint: 'Optional. Select all that apply.',
          columns: 3,
          options: const [
            'Chest',
            'Back',
            'Shoulders',
            'Arms',
            'Abs',
            'Glutes',
            'Quads',
            'Hamstrings',
            'Calves',
          ],
          values: _muscles,
          onToggle: (v) => toggle(_muscles, v),
        ),
        QStep.single(
          title: "What's your experience level?",
          options: const ['Beginner', 'Intermediate', 'Advanced'],
          columns: 1,
          value: _level,
          onPick: (v) => setState(() => _level = v),
        ),
        QStep.single(
          title: 'Where will you work out?',
          options: const ['At home', 'At the gym', 'Both'],
          columns: 1,
          value: _place,
          onPick: (v) => setState(() => _place = v),
        ),
        QStep.multi(
          title: 'What equipment do you have?',
          hint: 'Select everything you can use.',
          options: const [
            'No equipment',
            'Dumbbells',
            'Resistance bands',
            'Exercise mat',
            'Barbell & bench',
            'Gym machines',
          ],
          values: _equipment,
          onToggle: _toggleEquipment,
        ),
        QStep.single(
          title: 'Time per session?',
          options: const ['15 min', '30 min', '45 min', '60 min'],
          value: _length,
          onPick: (v) => setState(() => _length = v),
        ),
        QStep.single(
          title: 'How many days per week?',
          options: const ['2 days', '3 days', '4 days', '5 days', '6 days'],
          columns: 3,
          value: _days,
          onPick: (v) => setState(() => _days = v),
        ),
        QStep(
          title: 'What time do you wake up?',
          hint: 'Used to schedule your sessions.',
          builder: (context, next) => SetupField(_wakeUp, hint: '07:00'),
        ),
      ],
    );
  }
}

import '../theme/app_background.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/supabase_service.dart';
import '../widgets/design.dart';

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
    try {
      final uid = Supabase.instance.client.auth.currentUser!.id;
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
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      debugPrint('Workout generation error: $e');
      if (!mounted) return;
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
  }

  Widget _single(
    List<String> options,
    String value,
    ValueChanged<String> set, {
    int columns = 2,
  }) {
    return ChoiceGrid(
      columns: columns,
      options: options,
      selected: {value},
      onTap: (v) => setState(() => set(v)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const WorkoutBackground(child: Scaffold(body: Center(child: CircularProgressIndicator())));
    }

    if (_step == 1) {
      return SetupPage(
        workout: true,
        label: 'Workout plan setup',
        step: 1,
        title: 'Your goals.\nYour focus.',
        subtitle:
            "Tell us what you want to work on.\n"
            "We'll build a plan around your priorities.",
        buttonText: 'Continue',
        footnote: 'Next: equipment & routine',
        onNext: () => setState(() => _step = 2),
        children: [
          const Question("What's your main goal?"),
          _single(
            const [
              'Build strength',
              'Improve fitness',
              'Lose fat',
              'Move more',
            ],
            _aim,
            (v) => _aim = v,
          ),
          const Question(
            'Which area would you like to focus on?',
            hint: 'Choose your primary focus.',
          ),
          _single(
            const ['Full body', 'Upper body', 'Lower body', 'Core'],
            _area,
            (v) => _area = v,
          ),
          const Question(
            "Any muscles you'd like to prioritize?",
            hint: 'Select all that apply.',
          ),
          ChoiceGrid(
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
            selected: _muscles,
            onTap: (v) => setState(() {
              if (!_muscles.remove(v)) _muscles.add(v);
            }),
          ),
          const Question("What's your experience level?"),
          _single(
            const ['Beginner', 'Intermediate', 'Advanced'],
            _level,
            (v) => _level = v,
            columns: 3,
          ),
        ],
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) setState(() => _step = 1);
      },
      child: SetupPage(
        workout: true,
        label: 'Workout plan setup',
        step: 2,
        title: 'Your space.\nYour routine.',
        subtitle:
            'A plan that works with your equipment,\n'
            'time and everyday schedule.',
        buttonText: 'Generate my workout',
        footnote: 'Your personalized week is up next.',
        busy: _busy,
        onBack: _busy ? () {} : () => setState(() => _step = 1),
        onNext: _generate,
        children: [
          const Question('Where will you work out?'),
          _single(
            const ['At home', 'At the gym', 'Both'],
            _place,
            (v) => _place = v,
            columns: 3,
          ),
          const Question(
            'What equipment do you have?',
            hint: 'Select everything you can use.',
          ),
          ChoiceGrid(
            options: const [
              'No equipment',
              'Dumbbells',
              'Resistance bands',
              'Exercise mat',
              'Barbell & bench',
              'Gym machines',
            ],
            selected: _equipment,
            onTap: _toggleEquipment,
          ),
          const Question('Time you can dedicate per session'),
          _single(
            const ['15 min', '30 min', '45 min', '60 min'],
            _length,
            (v) => _length = v,
            columns: 4,
          ),
          const Question('How many days per week?'),
          _single(
            const ['2 days', '3 days', '4 days', '5 days', '6 days'],
            _days,
            (v) => _days = v,
            columns: 5,
          ),
          const Question('What time do you wake up?'),
          SetupField(_wakeUp, hint: '07:00'),
        ],
      ),
    );
  }
}

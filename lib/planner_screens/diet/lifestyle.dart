import 'package:flutter/material.dart';

import '../../models/onboarding_data.dart';
import '../../widgets/design.dart';
import '../../widgets/question_flow.dart';
import '../plangenerator.dart';

class LifeStyleAndHabits extends StatefulWidget {
  final String flow; // 'diet' or 'workout'

  const LifeStyleAndHabits({super.key, this.flow = 'diet'});

  @override
  State<LifeStyleAndHabits> createState() => _LifeStyleAndHabitsState();
}

class _LifeStyleAndHabitsState extends State<LifeStyleAndHabits> {
  String _meals = '';
  String _sleep = '';
  String _water = '';
  String _job = '';
  String _workoutType = '';
  String _place = '';
  String _budget = '';
  final _start = TextEditingController();
  final _end = TextEditingController();
  final _wakeUp = TextEditingController();
  final _office = TextEditingController();
  final _break = TextEditingController();

  bool get _diet => widget.flow != 'workout';

  @override
  void dispose() {
    for (final c in [_start, _end, _wakeUp, _office, _break]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickTime(TextEditingController c) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked != null && mounted) setState(() => c.text = picked.format(context));
  }

  Widget _time(String label, TextEditingController c, IconData icon) {
    return TextField(
      controller: c,
      readOnly: true,
      onTap: () => _pickTime(c),
      decoration: InputDecoration(
        labelText: label,
        hintText: 'Select time',
        prefixIcon: Icon(icon),
        suffixIcon: const Icon(Icons.access_time),
      ),
    );
  }

  QStep _single(
    String title,
    List<String> options,
    String value,
    ValueChanged<String> set, {
    int columns = 2,
    String? hint,
  }) => QStep.single(
    title: title,
    hint: hint,
    options: options,
    columns: columns,
    value: value,
    onPick: (v) => setState(() => set(v)),
  );

  void _go() {
    final data = OnboardingData.instance;
    data.mealsPerDay = _meals;
    data.sleepHours = _sleep;
    data.exercise = _workoutType;
    data.workoutPrefer = _place;
    data.wakeUp = _wakeUp.text;
    data.workoutTime = [
      _start.text.trim(),
      _end.text.trim(),
    ].where((t) => t.isNotEmpty).join(' - ');
    data.officeTime = _office.text;
    data.job = _job;
    data.breakTime = _break.text;
    data.waterIntake = _water;
    data.budget = _budget;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlanGenerator(
          mode: _diet ? PlanGenerationMode.diet : PlanGenerationMode.workout,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return QuestionFlow(
      label: 'Lifestyle & habits',
      finishLabel: 'Next',
      onFinish: _go,
      steps: [
        if (_diet) ...[
          _single(
            'How many meals do you prefer?',
            const ['2 Meals', '3 Meals', '4 Meals', '5 Meals'],
            _meals,
            (v) => _meals = v,
          ),
          _single(
            'How much do you sleep?',
            const [
              '< 5 hours',
              '5-6 hours',
              '6-7 hours',
              '7-8 hours',
              '8-9 hours',
              '9+ hours',
            ],
            _sleep,
            (v) => _sleep = v,
            hint: 'Hours per night.',
          ),
          _single(
            'How much water do you drink?',
            const ['1 lt', '2 lt', '3 lt', '4 lt', '5 lt', '6 lt'],
            _water,
            (v) => _water = v,
            hint: 'Litres per day.',
          ),
          _single(
            'What is your budget?',
            const [
              'upto 1000',
              'upto 2000',
              'upto 3000',
              'between 3000-5000',
              'above 5000',
              'budget free',
            ],
            _budget,
            (v) => _budget = v,
            hint: 'For 2 days of food.',
          ),
        ] else ...[
          _single(
            'What workout do you do?',
            const [
              'No Workout',
              'Walking',
              'Home Workout',
              'Gym Training',
              'Gym + Cardio',
              'Strength Training',
              'Cardio',
              'Sports',
            ],
            _workoutType,
            (v) => _workoutType = v,
          ),
          _single(
            'Where do you work out?',
            const ['At Home', 'At Gym', 'Both'],
            _place,
            (v) => _place = v,
            columns: 1,
          ),
        ],
        _single(
          'What do you do for work?',
          const [
            'Corporte Employee',
            'Student',
            'Professor',
            'Govt. Employee',
            'Service',
            'Other',
          ],
          _job,
          (v) => _job = v,
        ),
        QStep(
          title: 'Your day',
          hint: 'Helps us time your meals and sessions.',
          builder: (context, next) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Question('Job / office time'),
              SetupField(_office, hint: 'Eg: 9 AM - 6 PM'),
              const Question('Break / lunch time'),
              SetupField(_break, hint: 'Eg: 01:00 PM'),
            ],
          ),
        ),
        QStep(
          title: _diet ? 'Wake up time' : 'Workout and wake-up time',
          builder: (context, next) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_diet) ...[
                const Question('Gym / workout time'),
                Row(
                  children: [
                    Expanded(
                      child: _time('From', _start, Icons.play_arrow_rounded),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: _time('To', _end, Icons.stop_rounded)),
                  ],
                ),
              ],
              const Question('Wake up time'),
              SetupField(_wakeUp, hint: 'Example: 5:45 AM'),
            ],
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../../models/onboarding_data.dart';
import '../../widgets/design.dart';
import '../../widgets/question_flow.dart';
import 'lifestyle.dart';

class DietPreference extends StatefulWidget {
  const DietPreference({super.key});

  @override
  State<DietPreference> createState() => _DietPreferenceState();
}

class _DietPreferenceState extends State<DietPreference> {
  final Set<String> _prefs = {};
  final _allergy = TextEditingController();
  final _comment = TextEditingController();

  static const _options = [
    'Vegetarian',
    'Vegan',
    'Eggetarian',
    'Non-Vegetarian',
    'Jain',
    'Gluten Free',
    'Dairy Free',
    'Low Carbs',
    'Low Fat',
    'No Preference',
  ];

  @override
  void dispose() {
    _allergy.dispose();
    _comment.dispose();
    super.dispose();
  }

  void _go() {
    final data = OnboardingData.instance;
    data.dietaryPreferences = _prefs.toList();
    data.allergies = _allergy.text.trim();
    data.comments = _comment.text.trim();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LifeStyleAndHabits(flow: 'diet')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return QuestionFlow(
      label: 'Dietary preferences',
      finishLabel: 'Next',
      onFinish: _go,
      steps: [
        QStep(
          title: 'Dietary preferences',
          hint: 'Select all that apply.',
          valid: _prefs.isNotEmpty,
          builder: (context, next) => ChoiceGrid(
            options: _options,
            big: true,
            selected: _prefs,
            onTap: (v) => setState(() {
              if (!_prefs.remove(v)) _prefs.add(v);
            }),
          ),
        ),
        QStep(
          title: 'Allergies and notes',
          hint: 'Optional. We will keep these out of your plan.',
          builder: (context, next) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Question('Any food allergies?'),
              SetupField(_allergy, hint: 'Peanuts, dairy…'),
              const Question('Anything else we should know?'),
              SetupField(_comment, lines: 2, hint: 'Optional'),
            ],
          ),
        ),
      ],
    );
  }
}

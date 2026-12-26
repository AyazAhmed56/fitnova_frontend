import '../theme/app_background.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/supabase_service.dart';
import '../widgets/design.dart';
import '../widgets/generating_screen.dart';
import '../widgets/question_flow.dart';

/// Two-step meal plan questions, then plan generation.
class MealPlanSetup extends StatefulWidget {
  const MealPlanSetup({super.key});

  @override
  State<MealPlanSetup> createState() => _MealPlanSetupState();
}

class _MealPlanSetupState extends State<MealPlanSetup> {
  static const _diets = [
    'No preference',
    'Vegetarian',
    'Vegan',
    'Eggetarian',
    'Non-Vegetarian',
    'Pescatarian',
  ];
  static const _allergens = [
    'None',
    'Dairy',
    'Eggs',
    'Peanuts',
    'Tree nuts',
    'Soy',
    'Wheat / gluten',
    'Shellfish',
  ];

  final _service = SupabaseService();
  final _comments = TextEditingController();
  final _sleep = TextEditingController();
  final _water = TextEditingController();
  final _budget = TextEditingController();
  final _wakeUp = TextEditingController();

  Set<String> _diet = {'No preference'};
  Set<String> _allergies = {};
  String _meals = '3';
  int _step = 1;
  bool _loading = true;
  bool _loadFailed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_comments, _sleep, _water, _budget, _wakeUp]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final uid = Supabase.instance.client.auth.currentUser!.id;
      final profile = await _service.getUserProfile(uid);
      if (profile != null) {
        final saved = profile.dietaryPreferences
            .where((e) => e.trim().isNotEmpty && e != 'No Preference')
            .toSet();
        if (saved.isNotEmpty) _diet = saved;
        // Keep allergies typed elsewhere: they show up as extra options.
        _allergies = profile.allergies
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .map(
              (e) => _allergens.firstWhere(
                (a) => a.toLowerCase() == e.toLowerCase(),
                orElse: () => e,
              ),
            )
            .toSet();
        if (profile.mealsPerDay.isNotEmpty) _meals = profile.mealsPerDay;
        _comments.text = profile.comments;
        _sleep.text = profile.sleepHours;
        _water.text = profile.waterIntake;
        _budget.text = profile.budget;
        _wakeUp.text = profile.wakeUp;
      }
    } catch (e) {
      // Saving an empty form would wipe allergies, so stop here.
      debugPrint('Meal setup load error: $e');
      _loadFailed = true;
    }
    if (mounted) setState(() => _loading = false);
  }

  void _toggleDiet(String value) {
    setState(() {
      if (value == 'No preference') {
        _diet = {value};
      } else {
        _diet.remove('No preference');
        if (!_diet.remove(value)) _diet.add(value);
        if (_diet.isEmpty) _diet.add('No preference');
      }
    });
  }

  void _toggleAllergy(String value) {
    setState(() {
      if (value == 'None') {
        _allergies = {'None'};
      } else if (!_allergies.remove(value)) {
        _allergies
          ..remove('None')
          ..add(value);
      }
    });
  }

  Future<void> _generate() async {
    setState(() => _busy = true);
    final uid = Supabase.instance.client.auth.currentUser!.id;
    final result = await runWithGame(
      context,
      kind: 'meal',
      task: () async {
        await _service.updateProfileFields(uid, {
          'dietary_preferences': _diet
              .where((e) => e != 'No preference')
              .toList(),
          'allergies': _allergies.join(', '),
          'comments': _comments.text.trim(),
          'meals_per_day': _meals,
          'sleep_hours': _sleep.text.trim(),
          'water_intake': _water.text.trim(),
          'budget': _budget.text.trim(),
          'wake_up': _wakeUp.text.trim(),
        });
        await _service.generateAndSaveMealPlan(uid);
      },
    );
    if (!mounted) return;
    if (result == true) {
      Navigator.pop(context, true);
      return;
    }
    debugPrint('Meal generation error: $result');
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Could not create your meal plan. Please try again.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const AppBackground.diet(child: Scaffold(body: Center(child: CircularProgressIndicator())));
    }
    if (_loadFailed) {
      return AppBackground.diet(child: Scaffold(
        appBar: const TopBar('Meal plan setup'),
        body: const Center(
          child: Text('Could not load your profile. Please try again.'),
        ),
      ));
    }

    return QuestionFlow(
      label: 'Meal plan setup',
      finishLabel: 'Generate my meals',
      busy: _busy,
      onFinish: _generate,
      steps: [
        QStep.multi(
          title: "What's your dietary preference?",
          hint: 'Choose what suits you.',
          options: {..._diets, ..._diet}.toList(),
          values: _diet,
          onToggle: _toggleDiet,
          onNone: () => setState(() => _diet = {'No preference'}),
        ),
        QStep.multi(
          title: 'Any food allergies?',
          hint: 'Select all that apply.',
          options: {..._allergens, ..._allergies}.toList(),
          values: _allergies,
          onToggle: _toggleAllergy,
          onAll: () => setState(
            () => _allergies = _allergens.where((a) => a != 'None').toSet(),
          ),
          onNone: () => setState(() => _allergies = {'None'}),
        ),
        QStep.single(
          title: 'How many meals do you prefer?',
          hint: 'Include your main meals and snacks.',
          columns: 4,
          options: const ['2', '3', '4', '5+'],
          value: _meals,
          onPick: (v) => setState(() => _meals = v),
        ),
        QStep(
          title: 'Sleep and water',
          hint: 'Helps us tune your calories and hydration.',
          builder: (context, next) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Question('How many hours do you sleep?'),
              SetupField(_sleep, suffix: 'hours / night'),
              const Question('How much water do you drink?'),
              SetupField(_water, suffix: 'litres / day'),
            ],
          ),
        ),
        QStep(
          title: 'Budget and routine',
          builder: (context, next) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Question(
                "What's your food budget?",
                hint: 'Say whether it is per day, week or month.',
              ),
              SetupField(_budget, hint: '₹1,500 – ₹2,500 per week'),
              const Question('What time do you usually wake up?'),
              SetupField(_wakeUp, hint: '07:00'),
            ],
          ),
        ),
        QStep(
          title: 'Anything else?',
          hint: 'Optional. Other allergies, foods to avoid, or notes.',
          builder: (context, next) => SetupField(
            _comments,
            lines: 3,
            hint: 'Tell us anything else.',
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../../diet_display/widgets/selection_chip.dart';
import '../../models/onboarding_data.dart';
import '../../models/selection_item.dart';
import '../../widgets/image_choice.dart';
import '../../widgets/question_flow.dart';
import '../plangenerator.dart';

class HairScreen extends StatefulWidget {
  const HairScreen({super.key});

  @override
  State<HairScreen> createState() => _HairScreenState();
}

class _HairScreenState extends State<HairScreen> {
  final data = OnboardingData.instance;
  String _hair = '';
  String _scalp = '';
  final Set<String> _concerns = {};
  late final String _folder;

  static const _options = [
    'Hair Fall',
    'Dandruff',
    'Dry Hair',
    'Oily Hair',
    'Frizzy Hair',
    'Split Ends',
    'Thin Hair',
    'Slow Growth',
    'Damaged Hair',
  ];

  @override
  void initState() {
    super.initState();
    _hair = data.hairType;
    _scalp = data.scalpType;
    _concerns.addAll(data.hairConcerns);
    _folder = data.gender.toLowerCase() == 'female' ? 'female' : 'male';
  }

  List<SelectionItem> get _hairTypes => [
    for (final t in ['Straight', 'Wavy', 'Curly', 'Coily'])
      SelectionItem(
        title: t,
        image: 'assets/hair/$_folder/${t.toLowerCase()}.png',
      ),
  ];

  List<SelectionItem> get _scalpTypes => [
    for (final t in ['Normal', 'Dry', 'Oily', 'Sensitive'])
      SelectionItem(
        title: t,
        image: 'assets/hair/scalp/${t.toLowerCase()}.png',
      ),
  ];

  void _go() {
    data.hairType = _hair;
    data.scalpType = _scalp;
    data.hairConcerns = _concerns.toList();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const PlanGenerator(mode: PlanGenerationMode.hair),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return QuestionFlow(
      label: 'Hair profile',
      finishLabel: 'Next',
      onFinish: _go,
      steps: [
        QStep(
          title: "What's your hair type?",
          auto: true,
          builder: (context, next) => ImageChoice(
            items: _hairTypes,
            value: _hair,
            onPick: (v) {
              setState(() => _hair = v);
              next();
            },
          ),
        ),
        QStep(
          title: "What's your scalp type?",
          auto: true,
          builder: (context, next) => ImageChoice(
            items: _scalpTypes,
            value: _scalp,
            onPick: (v) {
              setState(() => _scalp = v);
              next();
            },
          ),
        ),
        QStep(
          title: 'Any hair concerns?',
          hint: 'Optional. Select all that apply.',
          builder: (context, next) => Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in _options)
                SelectionChip(
                  title: c,
                  selected: _concerns.contains(c),
                  onTap: () => setState(() {
                    if (!_concerns.remove(c)) _concerns.add(c);
                  }),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

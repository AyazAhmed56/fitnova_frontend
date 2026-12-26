import 'package:flutter/material.dart';

import '../../diet_display/widgets/selection_chip.dart';
import '../../models/onboarding_data.dart';
import '../../models/selection_item.dart';
import '../../widgets/image_choice.dart';
import '../../widgets/question_flow.dart';
import '../plangenerator.dart';

class SkinScreen extends StatefulWidget {
  const SkinScreen({super.key});

  @override
  State<SkinScreen> createState() => _SkinScreenState();
}

class _SkinScreenState extends State<SkinScreen> {
  final OnboardingData data = OnboardingData.instance;
  String _tone = '';
  final Set<String> _concerns = {};
  late final String _folder;

  static const _options = [
    'Acne',
    'Pimples',
    'Dark Spots',
    'Pigmentation',
    'Dry Skin',
    'Oily Skin',
    'Sensitive Skin',
    'Uneven Skin Tone',
    'Dull Skin',
    'Fine Lines',
  ];

  @override
  void initState() {
    super.initState();
    _tone = data.skinTone;
    _concerns.addAll(data.skinConcerns);
    _folder = data.gender.toLowerCase() == 'female' ? 'female' : 'male';
  }

  List<SelectionItem> get _tones => [
    for (final t in ['Fair', 'Wheatish', 'Medium', 'Dusky', 'Dark'])
      SelectionItem(
        title: t,
        image: 'assets/skin/$_folder/${t.toLowerCase()}.png',
      ),
  ];

  void _go() {
    data.skinTone = _tone;
    data.skinConcerns = _concerns.toList();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const PlanGenerator(mode: PlanGenerationMode.skin),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return QuestionFlow(
      label: 'Skin profile',
      finishLabel: 'Next',
      onFinish: _go,
      steps: [
        QStep(
          title: "What's your skin tone?",
          hint: 'Pick the closest match.',
          auto: true,
          builder: (context, next) => ImageChoice(
            items: _tones,
            value: _tone,
            onPick: (v) {
              setState(() => _tone = v);
              next();
            },
          ),
        ),
        QStep(
          title: 'Any skin concerns?',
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

import 'package:flutter/material.dart';

import '../models/onboarding_data.dart';
import '../services/profile_photo.dart';
import '../widgets/design.dart';
import '../widgets/question_flow.dart';
import 'goal.dart';

/// Basic details, one or two questions per slide.
class Infoscreen extends StatefulWidget {
  const Infoscreen({super.key});

  @override
  State<Infoscreen> createState() => _InfoscreenState();
}

class _InfoscreenState extends State<Infoscreen> {
  String? _gender;
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  final _phone = TextEditingController();
  final _medical = TextEditingController();

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _age, _height, _weight, _phone, _medical]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _age, _height, _weight, _phone, _medical]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _nameOk => _name.text.trim().isNotEmpty;

  bool get _ageOk {
    final age = int.tryParse(_age.text);
    return age != null && age > 0 && age < 120 && _gender != null;
  }

  bool _numOk(String text) {
    final v = double.tryParse(text);
    return v != null && v > 0 && v <= 300;
  }

  bool get _bodyOk => _numOk(_height.text) && _numOk(_weight.text);

  bool get _contactOk =>
      RegExp(r'^\d{10}$').hasMatch(_phone.text) &&
      _medical.text.trim().isNotEmpty;

  void _finish() {
    final data = OnboardingData.instance;
    data.fullName = _name.text.trim();
    data.age = int.tryParse(_age.text) ?? 0;
    data.gender = _gender ?? '';
    data.height = double.tryParse(_height.text) ?? 0;
    data.weight = double.tryParse(_weight.text) ?? 0;
    data.phone = int.tryParse(_phone.text) ?? 0;
    data.medical = _medical.text.trim();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const Goalscreen()),
    );
  }

  Widget _field(
    String label,
    TextEditingController c, {
    String? hint,
    String? suffix,
    TextInputType? type,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Question(label),
        TextField(
          controller: c,
          keyboardType: type,
          decoration: InputDecoration(hintText: hint, suffixText: suffix),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return QuestionFlow(
      label: 'Basic information',
      finishLabel: 'Next',
      onFinish: _finish,
      steps: [
        QStep(
          title: "Let's get to know you",
          hint: 'A profile photo is optional.',
          valid: _nameOk,
          builder: (context, next) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: ValueListenableBuilder<int>(
                  valueListenable: ProfilePhoto.version,
                  builder: (context, _, _) => ProfileAvatar(
                    radius: 48,
                    editBadge: true,
                    onTap: () => ProfilePhoto.chooseAndUpload(context),
                  ),
                ),
              ),
              _field('Full name', _name, hint: 'Enter your full name'),
            ],
          ),
        ),
        QStep(
          title: 'Age and gender',
          valid: _ageOk,
          builder: (context, next) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _field('Age', _age, hint: 'Years', type: TextInputType.number),
              const Question('Gender'),
              ChoiceGrid(
                options: const ['Male', 'Female', 'Other'],
                columns: 3,
                big: true,
                selected: {if (_gender != null) _gender!},
                onTap: (v) => setState(() => _gender = v),
              ),
            ],
          ),
        ),
        QStep(
          title: 'Height and weight',
          hint: 'Used to work out your calories and BMI.',
          valid: _bodyOk,
          builder: (context, next) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _field(
                'Height',
                _height,
                suffix: 'cm',
                type: const TextInputType.numberWithOptions(decimal: true),
              ),
              _field(
                'Weight',
                _weight,
                suffix: 'kg',
                type: const TextInputType.numberWithOptions(decimal: true),
              ),
            ],
          ),
        ),
        QStep(
          title: 'Contact and health',
          valid: _contactOk,
          builder: (context, next) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _field(
                'Phone number',
                _phone,
                hint: '10 digits',
                type: TextInputType.phone,
              ),
              _field(
                'Medical history',
                _medical,
                hint: 'Type NA if none',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

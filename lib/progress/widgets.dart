import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/design.dart';
import '../widgets/tracker.dart';

String fmt(double? value, [String unit = '']) {
  if (value == null) return '--';
  final text = value == value.roundToDouble() || value.abs() >= 100
      ? value.round().toString()
      : value.toStringAsFixed(1);
  return unit.isEmpty ? text : '$text $unit';
}

String percent(double? value) => value == null ? '--' : '${value.round()}%';

/// Change against the previous period, or nothing when it cannot be compared.
String change(double? now, double? before, [String unit = '']) {
  if (now == null || before == null) return 'No earlier data to compare';
  final diff = now - before;
  if (diff.abs() < 0.05) return 'Same as the previous period';
  return '${diff > 0 ? 'Up' : 'Down'} ${fmt(diff.abs(), unit)} '
      'on the previous period';
}

/// A white card with a heading.
class Section extends StatelessWidget {
  final String title;
  final Widget? action;
  final List<Widget> children;

  const Section(this.title, {super.key, this.action, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: headingStyle.copyWith(fontSize: 15),
                  ),
                ),
                ?action,
              ],
            ),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Small labelled numbers, as many per row as fit.
class Stats extends StatelessWidget {
  final Map<String, String> values;
  const Stats(this.values, {super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 420 ? 4 : 3;
        final width = (constraints.maxWidth - (columns - 1) * 8) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in values.entries)
              Container(
                width: width,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.tint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        entry.value,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ),
                    Text(
                      entry.key,
                      maxLines: 2,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A labelled bar showing how much of a target has been reached.
class TargetBar extends StatelessWidget {
  final String label;
  final double value;
  final double? target;
  final String unit;

  const TargetBar(
    this.label,
    this.value,
    this.target, {
    super.key,
    this.unit = 'g',
  });

  @override
  Widget build(BuildContext context) {
    final t = target;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label, style: const TextStyle(fontSize: 12.5)),
              ),
              Text(
                t == null
                    ? '${fmt(value, unit)} (no target)'
                    : '${fmt(value)} / ${fmt(t, unit)}  '
                          '(${(value / t * 100).round()}%)',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: t == null ? 0 : (value / t).clamp(0, 1),
            minHeight: 7,
            borderRadius: BorderRadius.circular(4),
            color: AppColors.primary,
            backgroundColor: AppColors.tint,
          ),
        ],
      ),
    );
  }
}

/// Runs a save, showing a message if it fails. Returns whether it worked.
Future<bool> attempt(BuildContext context, Future<void> Function() save) async {
  try {
    await save();
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save. ${'$e'.split('\n').first}')),
      );
    }
    return false;
  }
}

/// A dialog with number fields. Returns only the fields that were filled with
/// a value inside their range.
Future<Map<String, double>?> askNumbers(
  BuildContext context,
  String title,
  Map<String, ({String label, double min, double max, double? initial})> fields,
) {
  return showDialog<Map<String, double>>(
    context: context,
    builder: (_) => _NumberDialog(title, fields),
  );
}

class _NumberDialog extends StatefulWidget {
  final String title;
  final Map<String, ({String label, double min, double max, double? initial})>
  fields;

  const _NumberDialog(this.title, this.fields);

  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  final _form = GlobalKey<FormState>();
  late final _controllers = {
    for (final f in widget.fields.entries)
      f.key: TextEditingController(
        text: f.value.initial == null ? '' : fmt(f.value.initial),
      ),
  };

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(context, {
      for (final c in _controllers.entries)
        if (double.tryParse(c.value.text.trim()) case final v?) c.key: v,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title, style: const TextStyle(fontSize: 17)),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final f in widget.fields.entries)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextFormField(
                    controller: _controllers[f.key],
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(labelText: f.value.label),
                    validator: (text) {
                      if (text == null || text.trim().isEmpty) return null;
                      final v = double.tryParse(text.trim());
                      return v == null || v < f.value.min || v > f.value.max
                          ? 'Enter ${fmt(f.value.min)} to ${fmt(f.value.max)}'
                          : null;
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';
import '../widgets/design.dart';
import '../widgets/tracker.dart';
import 'analytics.dart';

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

/// Bar or line chart. Tap a point to read it. Days without data stay empty.
class Chart extends StatefulWidget {
  final String title;
  final List<Point> points;
  final String unit;
  final bool line;
  final double? target;

  const Chart(
    this.title,
    this.points, {
    super.key,
    this.unit = '',
    this.line = false,
    this.target,
  });

  @override
  State<Chart> createState() => _ChartState();
}

class _ChartState extends State<Chart> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    final known = points.where((p) => p.value != null).toList();
    final date = DateFormat('d MMM');
    final i = _selected;
    final picked = i != null && i < points.length ? points[i] : null;

    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.title,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          Text(
            picked != null
                ? '${date.format(picked.date)}: '
                      '${picked.value == null ? 'not logged' : fmt(picked.value, widget.unit)}'
                : known.isEmpty
                ? 'Nothing logged in this period'
                : 'Tap the chart for values'
                      '${widget.target == null ? '' : '  •  dashed line: target'}',
            style: const TextStyle(fontSize: 11, color: AppColors.muted),
          ),
          const SizedBox(height: 6),
          if (known.isNotEmpty) ...[
            LayoutBuilder(
              builder: (context, constraints) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (tap) => setState(() {
                  _selected =
                      (tap.localPosition.dx /
                              constraints.maxWidth *
                              points.length)
                          .floor()
                          .clamp(0, points.length - 1);
                }),
                child: CustomPaint(
                  size: Size(constraints.maxWidth, 110),
                  painter: _ChartPainter(
                    points,
                    widget.line,
                    widget.target,
                    _selected,
                  ),
                ),
              ),
            ),
            Row(
              children: [
                Text(
                  date.format(points.first.date),
                  style: const TextStyle(fontSize: 10, color: AppColors.muted),
                ),
                const Spacer(),
                Text(
                  date.format(points.last.date),
                  style: const TextStyle(fontSize: 10, color: AppColors.muted),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  final List<Point> points;
  final bool line;
  final double? target;
  final int? selected;

  _ChartPainter(this.points, this.line, this.target, this.selected);

  @override
  void paint(Canvas canvas, Size size) {
    final values = [for (final p in points) ?p.value];
    if (values.isEmpty) return;
    var top = math.max(values.reduce(math.max), target ?? 0);
    // Line charts zoom into the range so small changes stay visible.
    var bottom = line ? values.reduce(math.min) : 0.0;
    if (line && target != null) bottom = math.min(bottom, target!);
    if (top == bottom) {
      top += 1;
      bottom -= line ? 1 : 0;
    }

    final slot = size.width / points.length;
    double y(double v) =>
        size.height - 4 - (v - bottom) / (top - bottom) * (size.height - 10);

    final grid = Paint()..color = AppColors.border;
    canvas.drawLine(
      Offset(0, size.height - 1),
      Offset(size.width, size.height - 1),
      grid,
    );

    if (target != null) {
      for (var x = 0.0; x < size.width; x += 9) {
        canvas.drawLine(
          Offset(x, y(target!)),
          Offset(x + 5, y(target!)),
          Paint()
            ..color = AppColors.accent
            ..strokeWidth = 1.6,
        );
      }
    }

    final path = Path();
    var started = false;
    for (var i = 0; i < points.length; i++) {
      final v = points[i].value;
      if (v == null) continue;
      final x = slot * i + slot / 2;
      final color = i == selected ? AppColors.accent : AppColors.primary;
      if (line) {
        started ? path.lineTo(x, y(v)) : path.moveTo(x, y(v));
        started = true;
        canvas.drawCircle(
          Offset(x, y(v)),
          i == selected ? 4.5 : 2.6,
          Paint()..color = color,
        );
      } else {
        final width = math.max(2.0, math.min(18.0, slot * 0.6));
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(x - width / 2, y(v), x + width / 2, size.height - 1),
            topLeft: const Radius.circular(3),
            topRight: const Radius.circular(3),
          ),
          Paint()..color = color,
        );
      }
    }
    if (line) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = AppColors.primary,
      );
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.points != points || old.selected != selected;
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

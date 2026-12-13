import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../theme/app_theme.dart';
import '../widgets/design.dart';
import 'analytics.dart';
import 'widgets.dart';

const chartColors = [
  AppColors.primary,
  AppColors.accent,
  Color(0xFF7FA98F),
  AppColors.border,
];

/// Draws a chart in from zero when it first appears.
class Grow extends StatelessWidget {
  final Widget Function(double t) builder;
  const Grow(this.builder, {super.key});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 700),
    curve: Curves.easeOutCubic,
    builder: (_, t, _) => builder(t),
  );
}

/// Bar or area-line chart. Tap a point to read it. Days without data stay empty.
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
    const axis = TextStyle(fontSize: 10, color: AppColors.muted);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.title.isNotEmpty)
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
        const SizedBox(height: 8),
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
              child: Grow(
                (t) => CustomPaint(
                  size: Size(constraints.maxWidth, 130),
                  painter: _SeriesPainter(
                    points,
                    widget.line,
                    widget.target,
                    _selected,
                    t,
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              Text(date.format(points.first.date), style: axis),
              const Spacer(),
              Text(date.format(points.last.date), style: axis),
            ],
          ),
        ],
      ],
    );
  }
}

class _SeriesPainter extends CustomPainter {
  final List<Point> points;
  final bool line;
  final double? target;
  final int? selected;
  final double t;

  _SeriesPainter(this.points, this.line, this.target, this.selected, this.t);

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
    final floor = size.height - 1;
    double y(double v) =>
        floor - t * (3 + (v - bottom) / (top - bottom) * (size.height - 12));

    canvas.drawLine(
      Offset(0, floor),
      Offset(size.width, floor),
      Paint()..color = AppColors.border,
    );

    if (target != null) {
      final level =
          size.height -
          4 -
          (target! - bottom) / (top - bottom) * (size.height - 12);
      for (var x = 0.0; x < size.width; x += 9) {
        canvas.drawLine(
          Offset(x, level),
          Offset(x + 5, level),
          Paint()
            ..color = AppColors.accent
            ..strokeWidth = 1.6,
        );
      }
    }

    final dots = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final v = points[i].value;
      if (v == null) continue;
      final x = slot * i + slot / 2;
      final color = i == selected ? AppColors.accent : AppColors.primary;
      if (line) {
        dots.add(Offset(x, y(v)));
      } else {
        final width = math.max(2.0, math.min(20.0, slot * 0.6));
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(x - width / 2, y(v), x + width / 2, floor),
            topLeft: const Radius.circular(5),
            topRight: const Radius.circular(5),
          ),
          Paint()..color = color,
        );
      }
    }
    if (dots.isEmpty) return;

    final path = Path()..moveTo(dots.first.dx, dots.first.dy);
    for (final d in dots.skip(1)) {
      path.lineTo(d.dx, d.dy);
    }
    canvas.drawPath(
      Path.from(path)
        ..lineTo(dots.last.dx, floor)
        ..lineTo(dots.first.dx, floor)
        ..close(),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.primary.withValues(alpha: 0.28),
            AppColors.primary.withValues(alpha: 0),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = AppColors.primary,
    );
    for (final d in dots) {
      canvas.drawCircle(d, 2.8, Paint()..color = AppColors.primary);
    }
    if (selected case final i? when points[i].value != null) {
      canvas.drawCircle(
        Offset(slot * i + slot / 2, y(points[i].value!)),
        5,
        Paint()..color = AppColors.accent,
      );
    }
  }

  @override
  bool shouldRepaint(_SeriesPainter old) =>
      old.points != points || old.selected != selected || old.t != t;
}

/// Parts of a whole, with a figure in the middle and a legend beside it.
class Donut extends StatelessWidget {
  final Map<String, double> parts;
  final String centre;
  final String unit;

  const Donut(this.parts, {super.key, required this.centre, this.unit = ''});

  @override
  Widget build(BuildContext context) {
    final total = parts.values.fold<double>(0, (a, b) => a + b);

    return Row(
      children: [
        SizedBox.square(
          dimension: 118,
          child: Grow(
            (t) => CustomPaint(
              painter: _DonutPainter(parts.values.toList(), t),
              child: Center(
                child: Text(
                  centre,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, part) in parts.entries.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: chartColors[i % chartColors.length],
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          part.key,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      Text(
                        total == 0
                            ? '--'
                            : '${fmt(part.value, unit)}  '
                                  '${(part.value / total * 100).round()}%',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<double> values;
  final double t;
  _DonutPainter(this.values, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(9);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = AppColors.tint);

    final total = values.fold<double>(0, (a, b) => a + b);
    if (total <= 0) return;
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = values[i] / total * math.pi * 2 * t;
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        paint..color = chartColors[i % chartColors.length],
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.t != t || old.values.toString() != values.toString();
}

/// A spider web chart. Each value is from 0 to 1.
class Radar extends StatelessWidget {
  final Map<String, double> values;
  const Radar(this.values, {super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 210,
    child: Grow((t) => CustomPaint(painter: _RadarPainter(values, t))),
  );
}

class _RadarPainter extends CustomPainter {
  final Map<String, double> values;
  final double t;
  _RadarPainter(this.values, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2 - 26;
    final n = values.length;
    Offset at(int i, double r) {
      final a = -math.pi / 2 + math.pi * 2 * i / n;
      return centre + Offset(math.cos(a), math.sin(a)) * r;
    }

    Path ring(double Function(int i) r) {
      final path = Path()..moveTo(at(0, r(0)).dx, at(0, r(0)).dy);
      for (var i = 1; i < n; i++) {
        path.lineTo(at(i, r(i)).dx, at(i, r(i)).dy);
      }
      return path..close();
    }

    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..color = AppColors.border;
    for (var level = 1; level <= 4; level++) {
      canvas.drawPath(ring((_) => radius * level / 4), grid);
    }

    final list = values.values.toList();
    final shape = ring((i) => radius * list[i].clamp(0, 1) * t);
    canvas.drawPath(
      shape,
      Paint()..color = AppColors.primary.withValues(alpha: 0.25),
    );
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.primary,
    );

    var i = 0;
    for (final label in values.keys) {
      canvas.drawLine(centre, at(i, radius), grid);
      final text = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final p = at(i, radius + 14);
      final dx = (p.dx - text.width / 2).clamp(0.0, size.width - text.width);
      text.paint(canvas, Offset(dx, p.dy - text.height / 2));
      i++;
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.t != t || old.values.toString() != values.toString();
}

/// One square per day, one column per week. Darker means more was logged.
class Heatmap extends StatelessWidget {
  final List<DayStats> days;
  const Heatmap(this.days, {super.key});

  static int level(DayStats d) =>
      (d.eaten.isNotEmpty ? 1 : 0) +
      (d.workout != null ? 1 : 0) +
      (d.hasWater ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    final shown = days.length > 182 ? days.sublist(days.length - 182) : days;
    if (shown.isEmpty) return const SizedBox.shrink();
    Color color(int l) => l == 0
        ? AppColors.tint
        : AppColors.primary.withValues(alpha: 0.3 + l * 0.233);

    Widget square(DayStats d) => Tooltip(
      message: '${DateFormat('d MMM').format(d.date)}: ${level(d)} of 3',
      triggerMode: TooltipTriggerMode.tap,
      child: Container(
        decoration: BoxDecoration(
          color: color(level(d)),
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
    const note = Text(
      'One square per day. Darker means more of meals, workout and water '
      'was logged.',
      style: mutedStyle,
    );

    // A week or two reads better as a single row with the weekday under it.
    if (shown.length <= 14) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (final d in shown)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Column(
                      children: [
                        AspectRatio(aspectRatio: 1, child: square(d)),
                        Text(
                          DateFormat('E').format(d.date).substring(0, 1),
                          style: mutedStyle,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          note,
        ],
      );
    }

    final cells = <Widget?>[
      for (var i = 1; i < shown.first.date.weekday; i++) null,
      for (final d in shown) square(d),
    ];
    final weeks = (cells.length / 7).ceil();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final side = math.min(22.0, box.maxWidth / weeks - 3);
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var w = 0; w < weeks; w++)
                  Column(
                    children: [
                      for (var d = 0; d < 7; d++)
                        Container(
                          width: side,
                          height: side,
                          margin: const EdgeInsets.all(1.5),
                          child: w * 7 + d < cells.length
                              ? cells[w * 7 + d]
                              : null,
                        ),
                    ],
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 6),
        note,
      ],
    );
  }
}

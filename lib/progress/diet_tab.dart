import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../navigation/main_tab.dart';
import '../widgets/design.dart';
import 'analytics.dart';
import 'charts.dart';
import 'repository.dart';
import 'sub_views.dart';
import 'widgets.dart';

/// Diet analytics. Meals and water are logged on the Diet screen.
class DietTab extends StatelessWidget {
  final ProgressData data;
  final Future<void> Function()? onRefresh;
  const DietTab(this.data, {super.key, this.onRefresh});

  @override
  Widget build(BuildContext context) {
    return SubViews({
      'Summary': () => [_today(context), _period()],
      'Trends': () => [_Trends(data)],
      'Weight': () => [WeightSection(data)],
    }, onRefresh: onRefresh);
  }

  Widget _today(BuildContext context) {
    final day = data.todayStats;
    final water = day.target('water_ml');
    return Section(
      'Today',
      action: TextButton(
        onPressed: () => openTab(context, 1),
        child: const Text('Log meals'),
      ),
      children: [
        TargetBar(
          'Calories',
          day.total('calories') ?? 0,
          day.target('calories'),
          unit: 'kcal',
        ),
        TargetBar(
          'Protein',
          day.total('protein_g') ?? 0,
          day.target('protein_g'),
        ),
        TargetBar('Carbs', day.total('carbs_g') ?? 0, day.target('carbs_g')),
        TargetBar('Fat', day.total('fat_g') ?? 0, day.target('fat_g')),
        TargetBar('Water', day.water.toDouble(), water, unit: 'ml'),
      ],
    );
  }

  Widget _period() {
    final now = DietSummary.of(data.current, data.today);
    final before = DietSummary.of(data.previous, data.today);
    final date = DateFormat('d MMM');
    String extreme(DayStats? d) => d == null
        ? '--'
        : '${date.format(d.date)}: ${fmt(d.total('calories'), 'kcal')}';

    return Section(
      'This period',
      children: [
        // Energy from each macro: 4 kcal per gram, 9 for fat.
        Donut(
          {
            'Protein': (now.protein ?? 0) * 4,
            'Carbs': (now.carbs ?? 0) * 4,
            'Fat': (now.fat ?? 0) * 9,
          },
          centre: now.calories == null
              ? 'No meals\nlogged'
              : '${now.calories!.round()}\nkcal/day',
          unit: 'kcal',
        ),
        const SizedBox(height: 12),
        Stats({
          'Meals eaten': '${now.completed}',
          'Meals skipped': '${now.skipped}',
          'Planned vs eaten': '${now.plannedEaten}/${now.plannedMeals}',
          'Diet adherence': percent(now.adherence),
          'Nutrition target': percent(now.achievement),
          'Days logged': '${now.loggedDays}/${data.period.length}',
        }),
        const SizedBox(height: 8),
        Text(
          'Calories: ${change(now.calories, before.calories, 'kcal')}',
          style: mutedStyle,
        ),
        Text(
          'Adherence: ${change(now.adherence, before.adherence, 'points')}',
          style: mutedStyle,
        ),
        Text('Highest day: ${extreme(now.highest)}', style: mutedStyle),
        Text('Lowest day: ${extreme(now.lowest)}', style: mutedStyle),
      ],
    );
  }
}

/// One large chart at a time, chosen from a row of chips.
class _Trends extends StatefulWidget {
  final ProgressData data;
  const _Trends(this.data);

  @override
  State<_Trends> createState() => _TrendsState();
}

class _TrendsState extends State<_Trends> {
  static const _metrics = {
    'Calories': ('calories', 'kcal'),
    'Protein': ('protein_g', 'g'),
    'Carbs': ('carbs_g', 'g'),
    'Fat': ('fat_g', 'g'),
    'Water': ('water_ml', 'ml'),
    'Adherence': ('', '%'),
  };
  String _metric = 'Calories';

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final (key, unit) = _metrics[_metric]!;
    DayStats day(DateTime d) => data.days[dayKey(d)] ?? DayStats(d);

    double? value(DateTime d) {
      final s = day(d);
      if (_metric == 'Water') return s.hasWater ? s.water.toDouble() : null;
      if (_metric == 'Adherence') {
        return s.meals.isEmpty
            ? null
            : DietSummary.of([s], data.today).adherence;
      }
      return s.total(key);
    }

    // The most recent target, drawn as a line on the chart.
    double? target;
    for (final d in data.current) {
      target = d.target(key) ?? target;
    }

    return Section(
      'Trends',
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final name in _metrics.keys)
              ChoiceChip(
                label: Text(name, style: const TextStyle(fontSize: 11)),
                selected: name == _metric,
                onSelected: (_) => setState(() => _metric = name),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Chart(
          _metric,
          chartPoints(data.period, value),
          key: ValueKey(_metric),
          unit: unit,
          target: target,
          line: _metric == 'Adherence',
        ),
        const SizedBox(height: 6),
        Text(
          data.period.length <= 31
              ? 'Daily totals'
              : data.period.length <= 190
              ? 'Average logged day, by week'
              : 'Average logged day, by month',
          style: mutedStyle,
        ),
      ],
    );
  }
}

/// Weight history and the button to log it.
class WeightSection extends StatelessWidget {
  final ProgressData data;
  const WeightSection(this.data, {super.key});

  @override
  Widget build(BuildContext context) {
    final start = data.startWeight;
    final current = data.currentWeight;
    final date = DateFormat('d MMM');

    // The last entry of each day.
    final byDay = <String, double>{
      for (final row in data.weights)
        '${row['log_date']}': numberOf(row['weight_kg'])!,
    };
    final shown = [
      for (final day in data.period.days)
        if (byDay[dayKey(day)] case final kg?) Point(day, kg),
    ];

    return Section(
      'Body weight',
      action: TextButton.icon(
        onPressed: () async {
          final v = await askNumbers(context, 'Log weight', {
            'kg': (label: 'Weight (kg)', min: 20, max: 400, initial: current),
          });
          if (v?['kg'] case final kg? when context.mounted) {
            await attempt(
              context,
              () => ProgressRepository.instance.addWeight(kg),
            );
          }
        },
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Log'),
      ),
      children: [
        Stats({
          'Starting (kg)': fmt(start),
          'Current (kg)': fmt(current),
          'Target (kg)': fmt(data.targetWeight),
          'Change (kg)': start == null || current == null
              ? '--'
              : '${current > start ? '+' : ''}${fmt(current - start)}',
        }),
        const SizedBox(height: 10),
        if (data.weights.isEmpty)
          const Text(
            'Log your weight to start a history. The current value comes from '
            'your profile.',
            style: mutedStyle,
          )
        else ...[
          Chart('Weight', shown, unit: 'kg', line: true),
          const SizedBox(height: 6),
          Text(
            data.weights.reversed
                .take(3)
                .map(
                  (row) =>
                      '${date.format(DateTime.parse('${row['log_date']}'))}: '
                      '${fmt(numberOf(row['weight_kg']), 'kg')}',
                )
                .join('   •   '),
            style: mutedStyle,
          ),
        ],
      ],
    );
  }
}

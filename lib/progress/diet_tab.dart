import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';
import '../utils/plan_data.dart';
import '../widgets/design.dart';
import '../widgets/tracker.dart';
import 'analytics.dart';
import 'repository.dart';
import 'widgets.dart';

class DietTab extends StatelessWidget {
  final ProgressData data;
  const DietTab(this.data, {super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _Today(data),
        _Meals(data),
        _Water(data),
        ..._history(),
      ],
    );
  }

  List<Widget> _history() {
    final now = DietSummary.of(data.current, data.today);
    final before = DietSummary.of(data.previous, data.today);
    final period = data.period;
    DayStats day(DateTime d) => data.days[dayKey(d)] ?? DayStats(d);

    // The most recent target, drawn as a line on the charts.
    double? target(String key) {
      for (final d in data.current.reversed) {
        if (d.target(key) case final value?) return value;
      }
      return null;
    }

    Widget nutrient(String title, String key, String unit) => Chart(
      title,
      chartPoints(period, (d) => day(d).total(key)),
      unit: unit,
      target: target(key),
    );

    final date = DateFormat('d MMM');
    String extreme(DayStats? d) => d == null
        ? '--'
        : '${date.format(d.date)}: ${fmt(d.total('calories'), 'kcal')}';

    return [
      Section(
        'This period',
        children: [
          Stats({
            'Avg calories per logged day': fmt(now.calories),
            'Avg protein (g)': fmt(now.protein),
            'Avg carbs (g)': fmt(now.carbs),
            'Avg fat (g)': fmt(now.fat),
            'Meals completed': '${now.completed}',
            'Meals skipped': '${now.skipped}',
            'Planned vs eaten': '${now.plannedEaten}/${now.plannedMeals}',
            'Diet adherence': percent(now.adherence),
            'Nutrition target': percent(now.achievement),
            'Days logged': '${now.loggedDays}/${period.length}',
          }),
          const SizedBox(height: 10),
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
      ),
      Section(
        'Calories and macros',
        children: [
          Text(
            period.length <= 31
                ? 'Daily totals'
                : period.length <= 190
                ? 'Average logged day, by week'
                : 'Average logged day, by month',
            style: mutedStyle,
          ),
          nutrient('Calories', 'calories', 'kcal'),
          nutrient('Protein', 'protein_g', 'g'),
          nutrient('Carbohydrates', 'carbs_g', 'g'),
          nutrient('Fat', 'fat_g', 'g'),
          Chart(
            'Diet adherence',
            chartPoints(period, (d) {
              final s = day(d);
              return s.meals.isEmpty
                  ? null
                  : DietSummary.of([s], data.today).adherence;
            }),
            unit: '%',
          ),
          Chart(
            'Water',
            chartPoints(period, (d) {
              final s = day(d);
              return s.hasWater ? s.water.toDouble() : null;
            }),
            unit: 'ml',
            target: target('water_ml'),
          ),
        ],
      ),
      _Weight(data),
    ];
  }
}

/// Calories and macros eaten today against today's targets.
class _Today extends StatelessWidget {
  final ProgressData data;
  const _Today(this.data);

  @override
  Widget build(BuildContext context) {
    final day = data.todayStats;
    final eaten = day.total('calories') ?? 0;
    final target = day.target('calories');

    return Section(
      "Today's nutrition",
      children: [
        Row(
          children: [
            ProgressRing(
              value: target == null ? 0 : eaten / target,
              label: target == null
                  ? '--'
                  : '${(eaten / target * 100).round()}%',
              size: 92,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${fmt(eaten)} kcal eaten',
                    style: headingStyle.copyWith(fontSize: 20),
                  ),
                  Text(
                    target == null
                        ? 'No diet plan is active. Generate one to get targets.'
                        : 'Target ${fmt(target)} kcal  •  '
                              '${eaten > target ? '${fmt(eaten - target)} over' : '${fmt(target - eaten)} remaining'}',
                    style: mutedStyle,
                  ),
                ],
              ),
            ),
          ],
        ),
        TargetBar(
          'Protein',
          day.total('protein_g') ?? 0,
          day.target('protein_g'),
        ),
        TargetBar('Carbs', day.total('carbs_g') ?? 0, day.target('carbs_g')),
        TargetBar('Fat', day.total('fat_g') ?? 0, day.target('fat_g')),
      ],
    );
  }
}

/// Today's planned meals and extras, each logged only by an explicit button.
class _Meals extends StatelessWidget {
  final ProgressData data;
  const _Meals(this.data);

  @override
  Widget build(BuildContext context) {
    final logs = {
      for (final m in data.todayStats.meals) '${m['meal_key']}': m,
    };
    final planned = {for (final m in data.todayMeals) mealId(m)};

    return Section(
      "Today's meals",
      action: TextButton.icon(
        onPressed: () => _edit(context, null, null),
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Extra food'),
      ),
      children: [
        if (data.todayMeals.isEmpty && logs.isEmpty)
          const Text(
            'No meals yet. Generate a diet plan, or add what you ate.',
            style: mutedStyle,
          ),
        for (final meal in data.todayMeals)
          _row(context, meal, logs[mealId(meal)]),
        // Extras, and meals logged from a plan that has since been replaced.
        for (final entry in logs.entries)
          if (!planned.contains(entry.key)) _row(context, null, entry.value),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    Map<String, dynamic>? meal,
    Map<String, dynamic>? log,
  ) {
    final status = log?['status'];
    final eaten = status == 'completed';
    final skipped = status == 'skipped';
    final title = '${log?['title'] ?? meal?['title'] ?? 'Meal'}';
    final type = '${log?['meal_type'] ?? meal?['type'] ?? 'Meal'}';
    final time = '${meal?['time'] ?? ''}';
    final kcal = numberOf(log?['calories'] ?? meal?['calories']);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(
            eaten
                ? Icons.check_circle
                : skipped
                ? Icons.cancel
                : Icons.radio_button_unchecked,
            color: skipped ? AppColors.muted : AppColors.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  [
                    if (time.isNotEmpty) time,
                    type,
                    if (kcal != null) '${fmt(kcal)} kcal',
                    eaten
                        ? 'Eaten'
                        : skipped
                        ? 'Skipped'
                        : 'Not logged',
                  ].join('  •  '),
                  style: mutedStyle,
                ),
              ],
            ),
          ),
          if (!eaten)
            IconButton(
              tooltip: 'I ate this',
              icon: const Icon(Icons.check, color: AppColors.primary),
              onPressed: () => attempt(context, () => _save(meal, log, true)),
            ),
          PopupMenuButton<String>(
            tooltip: 'More',
            onSelected: (choice) {
              switch (choice) {
                case 'skip':
                  attempt(context, () => _save(meal, log, false));
                case 'edit':
                  _edit(context, meal, log);
                case 'clear':
                  attempt(
                    context,
                    () => ProgressRepository.instance.removeMeal(
                      '${log?['meal_key']}',
                    ),
                  );
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'skip', child: Text('Skip')),
              const PopupMenuItem(
                value: 'edit',
                child: Text('I ate something else / edit'),
              ),
              if (log != null)
                const PopupMenuItem(value: 'clear', child: Text('Clear log')),
            ],
          ),
        ],
      ),
    );
  }

  /// Logs the planned values, or the values already recorded for this meal.
  Future<void> _save(
    Map<String, dynamic>? meal,
    Map<String, dynamic>? log,
    bool eaten,
  ) {
    double? value(String logKey, String mealKey) =>
        numberOf(log?[logKey] ?? meal?[mealKey]);
    return ProgressRepository.instance.logMeal(
      key: '${log?['meal_key'] ?? mealId(meal!)}',
      type: '${log?['meal_type'] ?? meal?['type'] ?? 'Meal'}',
      title: '${log?['title'] ?? meal?['title'] ?? ''}',
      eaten: eaten,
      planned: log?['planned'] ?? meal != null,
      calories: value('calories', 'calories'),
      protein: value('protein_g', 'protein'),
      carbs: value('carbs_g', 'carbs'),
      fat: value('fat_g', 'fat'),
    );
  }

  Future<void> _edit(
    BuildContext context,
    Map<String, dynamic>? meal,
    Map<String, dynamic>? log,
  ) async {
    final result = await showDialog<_Food>(
      context: context,
      builder: (_) => _FoodDialog(
        _Food(
          '${log?['title'] ?? meal?['title'] ?? ''}',
          numberOf(log?['calories'] ?? meal?['calories']),
          numberOf(log?['protein_g'] ?? meal?['protein']),
          numberOf(log?['carbs_g'] ?? meal?['carbs']),
          numberOf(log?['fat_g'] ?? meal?['fat']),
        ),
      ),
    );
    if (result == null || !context.mounted) return;

    final extra = meal == null && log == null;
    await attempt(
      context,
      () => ProgressRepository.instance.logMeal(
        key: extra
            ? 'extra:${DateTime.now().millisecondsSinceEpoch}'
            : '${log?['meal_key'] ?? mealId(meal!)}',
        type: extra
            ? 'Additional'
            : '${log?['meal_type'] ?? meal?['type'] ?? 'Meal'}',
        title: result.title,
        eaten: true,
        planned: extra ? false : (log?['planned'] ?? true),
        calories: result.calories,
        protein: result.protein,
        carbs: result.carbs,
        fat: result.fat,
      ),
    );
  }
}

class _Food {
  final String title;
  final double? calories, protein, carbs, fat;
  const _Food(this.title, this.calories, this.protein, this.carbs, this.fat);
}

class _FoodDialog extends StatefulWidget {
  final _Food food;
  const _FoodDialog(this.food);

  @override
  State<_FoodDialog> createState() => _FoodDialogState();
}

class _FoodDialogState extends State<_FoodDialog> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.food.title);
  late final _numbers = [
    for (final (label, value) in [
      ('Calories (kcal)', widget.food.calories),
      ('Protein (g)', widget.food.protein),
      ('Carbs (g)', widget.food.carbs),
      ('Fat (g)', widget.food.fat),
    ])
      (label, TextEditingController(text: value == null ? '' : fmt(value))),
  ];

  @override
  void dispose() {
    _title.dispose();
    for (final n in _numbers) {
      n.$2.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    double? read(int i) => double.tryParse(_numbers[i].$2.text.trim());

    return AlertDialog(
      title: const Text('What did you eat?', style: TextStyle(fontSize: 17)),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Food'),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Enter a name'
                    : null,
              ),
              for (final (label, controller) in _numbers)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextFormField(
                    controller: controller,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(labelText: label),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      final n = double.tryParse(v.trim());
                      return n == null || n < 0 || n > 10000
                          ? 'Enter a valid number'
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
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(
              context,
              _Food(_title.text.trim(), read(0), read(1), read(2), read(3)),
            );
          },
          child: const Text('Log as eaten'),
        ),
      ],
    );
  }
}

class _Water extends StatefulWidget {
  final ProgressData data;
  const _Water(this.data);

  @override
  State<_Water> createState() => _WaterState();
}

class _WaterState extends State<_Water> {
  /// Stops a double tap from adding the same glass twice.
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    await attempt(context, action);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final repo = ProgressRepository.instance;
    final day = widget.data.todayStats;
    final target = day.target('water_ml');
    final time = DateFormat('h:mm a');

    return Section(
      'Water today',
      children: [
        Text(
          target == null
              ? '${day.water} ml'
              : '${day.water} of ${fmt(target)} ml  •  '
                    '${day.water >= target ? 'goal reached' : '${fmt(target - day.water)} ml left'}',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: target == null ? 0 : (day.water / target).clamp(0, 1),
          minHeight: 9,
          borderRadius: BorderRadius.circular(5),
          color: AppColors.primary,
          backgroundColor: AppColors.tint,
        ),
        if (target != null)
          Text(
            '${(day.water / target * 100).round()}% of your goal',
            style: mutedStyle,
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final ml in [250, 500, 750])
              OutlinedButton(
                onPressed: _busy ? null : () => _run(() => repo.addWater(ml)),
                child: Text('+$ml ml'),
              ),
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () async {
                      final v = await askNumbers(context, 'Add water', {
                        'ml': (
                          label: 'Amount (ml)',
                          min: 1,
                          max: 5000,
                          initial: null,
                        ),
                      });
                      if (v?['ml'] case final ml?) {
                        _run(() => repo.addWater(ml.round()));
                      }
                    },
              child: const Text('Custom'),
            ),
          ],
        ),
        if (widget.data.todayWater.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text('Today\'s entries (tap × to undo)', style: mutedStyle),
          Wrap(
            spacing: 6,
            children: [
              for (final row in widget.data.todayWater)
                InputChip(
                  label: Text(
                    '${row['amount_ml']} ml  '
                    '${time.format(DateTime.parse('${row['created_at']}').toLocal())}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  onDeleted: _busy
                      ? null
                      : () => _run(() => repo.removeWater('${row['id']}')),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Weight extends StatelessWidget {
  final ProgressData data;
  const _Weight(this.data);

  @override
  Widget build(BuildContext context) => WeightSection(data);
}

/// Weight history; shared with the overall tab.
class WeightSection extends StatelessWidget {
  final ProgressData data;
  const WeightSection(this.data, {super.key});

  @override
  Widget build(BuildContext context) {
    final start = data.startWeight;
    final current = data.currentWeight;
    final date = DateFormat('d MMM yyyy');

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
        if (data.weights.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Log your weight to start a history. The current value comes '
              'from your profile.',
              style: mutedStyle,
            ),
          )
        else ...[
          const SizedBox(height: 8),
          Chart('Weight', shown, unit: 'kg', line: true),
          for (final row in data.weights.reversed.take(5))
            Text(
              '${date.format(DateTime.parse('${row['log_date']}'))}: '
              '${fmt(numberOf(row['weight_kg']), 'kg')}',
              style: mutedStyle,
            ),
        ],
      ],
    );
  }
}

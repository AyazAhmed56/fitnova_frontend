import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';
import '../utils/plan_data.dart';
import '../widgets/design.dart';
import '../widgets/tracker.dart';
import 'analytics.dart';
import 'repository.dart';
import 'widgets.dart';

/// Today's planned meals and extras, each logged only by an explicit button.
class TodayMeals extends StatelessWidget {
  final List<Map<String, dynamic>> meals;
  final List<Map<String, dynamic>> logged;
  final ValueChanged<Map<String, dynamic>> onOpen;

  const TodayMeals({
    super.key,
    required this.meals,
    required this.logged,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final logs = {for (final m in logged) '${m['meal_key']}': m};
    final planned = {for (final m in meals) mealId(m)};

    return Section(
      "Today's meals",
      action: TextButton.icon(
        onPressed: () => _edit(context, null, null),
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Extra food'),
      ),
      children: [
        if (meals.isEmpty && logs.isEmpty)
          const Text(
            'No meals yet. Generate a diet plan, or add what you ate.',
            style: mutedStyle,
          ),
        for (final meal in meals) _row(context, meal, logs[mealId(meal)]),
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
          // The tick is the only thing that marks a meal as eaten.
          IconButton(
            tooltip: eaten ? 'Undo' : 'I ate this',
            padding: EdgeInsets.zero,
            icon: Icon(
              eaten
                  ? Icons.check_circle
                  : skipped
                  ? Icons.cancel
                  : Icons.radio_button_unchecked,
              size: 28,
              color: skipped ? AppColors.muted : AppColors.primary,
            ),
            onPressed: () => attempt(
              context,
              () => eaten
                  ? ProgressRepository.instance.removeMeal(
                      '${log?['meal_key']}',
                    )
                  : _save(meal, log, true),
            ),
          ),
          if (meal != null) ...[
            GestureDetector(
              onTap: () => onOpen(meal),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox.square(
                  dimension: 52,
                  child: Photo(meal['imageUrl']?.toString()),
                ),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: InkWell(
              onTap: meal == null ? null : () => onOpen(meal),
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
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Enter a name' : null,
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

class TodayWater extends StatefulWidget {
  final List<Map<String, dynamic>> entries;
  final double? target;
  const TodayWater({super.key, required this.entries, this.target});

  @override
  State<TodayWater> createState() => _WaterState();
}

class _WaterState extends State<TodayWater> {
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
    final target = widget.target;
    final total = widget.entries.fold<int>(
      0,
      (sum, row) => sum + (numberOf(row['amount_ml']) ?? 0).round(),
    );
    final time = DateFormat('h:mm a');

    return Section(
      'Water today',
      children: [
        Text(
          target == null
              ? '${total} ml'
              : '${total} of ${fmt(target)} ml  •  '
                    '${total >= target ? 'goal reached' : '${fmt(target - total)} ml left'}',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: target == null ? 0 : (total / target).clamp(0, 1),
          minHeight: 9,
          borderRadius: BorderRadius.circular(5),
          color: AppColors.primary,
          backgroundColor: AppColors.tint,
        ),
        if (target != null)
          Text(
            '${(total / target * 100).round()}% of your goal',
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
        if (widget.entries.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text('Today\'s entries (tap × to undo)', style: mutedStyle),
          Wrap(
            spacing: 6,
            children: [
              for (final row in widget.entries)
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

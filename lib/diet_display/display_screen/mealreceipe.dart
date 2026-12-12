import '../../theme/app_background.dart';
import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/app_nav_bar.dart';
import '../../widgets/design.dart';

class MealRecipeScreen extends StatelessWidget {
  final Map<String, dynamic> meal;

  const MealRecipeScreen({super.key, required this.meal});

  String _text(String key) => (meal[key] ?? '').toString().trim();

  List<dynamic> _list(String key) {
    final value = meal[key];
    if (value is List) return value;
    return value == null || value.toString().isEmpty ? [] : [value];
  }

  /// Splits "100 g moong dal" or "Moong dal - 100 g" into name and quantity.
  static (String, String) _ingredient(dynamic item) {
    if (item is Map) {
      return (
        (item['name'] ?? item['item'] ?? '').toString(),
        (item['quantity'] ?? item['amount'] ?? '').toString(),
      );
    }
    final text = item.toString().trim();
    const amount =
        r'(\d[\d./ -]*\s*(?:(?:g|kg|ml|l|tsp|tbsp|cups?|katori|pieces?|pcs|'
        r'medium|small|large|slices?|glass)\b)?)';

    final leading = RegExp(
      '^$amount\\s+(.+)\$',
      caseSensitive: false,
    ).firstMatch(text);
    if (leading != null) return (leading[2]!, leading[1]!.trim());

    final trailing = RegExp(
      '^(.+?)\\s*[-:(]\\s*$amount\\)?\$',
      caseSensitive: false,
    ).firstMatch(text);
    if (trailing != null) return (trailing[1]!, trailing[2]!.trim());

    return (text, '');
  }

  @override
  Widget build(BuildContext context) {
    final image = _text('imageUrl');
    final ingredients = _list('ingredients').map(_ingredient).toList();
    final steps = _list('instructions').map((e) => e.toString()).toList();
    final section = headingStyle.copyWith(fontSize: 17);
    final facts = [
      (Icons.schedule, _text('prepTime'), 'prep'),
      (Icons.group, _text('servings'), 'serve'),
      (Icons.local_fire_department_outlined, _text('calories'), 'calories'),
      (Icons.layers, _text('difficulty'), 'level'),
      (Icons.fitness_center, _text('protein'), 'protein'),
      (Icons.grain, _text('carbs'), 'carbs'),
      (Icons.water_drop_outlined, _text('fat'), 'fat'),
    ].where((f) => f.$2.isNotEmpty).toList();

    final placeholder = Container(
      color: AppColors.tint,
      child: const Icon(Icons.restaurant, size: 64, color: AppColors.primary),
    );

    return AppBackground.diet(child: Scaffold(
      bottomNavigationBar: const AppNavBar(),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Stack(
            children: [
              SizedBox(
                height: 250,
                width: double.infinity,
                child: image.isEmpty
                    ? placeholder
                    : Image.network(
                        image,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => placeholder,
                      ),
              ),
              const Positioned(
                top: 8,
                left: 8,
                child: SafeArea(
                  child: CircleAvatar(
                    backgroundColor: Colors.white,
                    child: BackButton(color: AppColors.primaryDark),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        _text('title'),
                        style: headingStyle.copyWith(fontSize: 21),
                      ),
                    ),
                    if (_text('type').isNotEmpty)
                      Chip(
                        label: Text(_text('type')),
                        backgroundColor: AppColors.tint,
                        side: BorderSide.none,
                      ),
                  ],
                ),
                Text(
                  [
                    _text('time'),
                    _text('quantity'),
                  ].where((e) => e.isNotEmpty).join('  •  '),
                  style: mutedStyle,
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 10,
                  children: [for (final f in facts) _Fact(f.$1, f.$2, f.$3)],
                ),
                if (ingredients.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Text('Ingredients', style: section),
                      const Spacer(),
                      Text('${ingredients.length} items', style: mutedStyle),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppColors.tint,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < ingredients.length; i++) ...[
                          if (i > 0)
                            const Divider(height: 1, color: Colors.white),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            child: Row(
                              children: [
                                Expanded(child: Text(ingredients[i].$1)),
                                const SizedBox(width: 10),
                                Text(
                                  ingredients[i].$2,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                if (steps.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  Text('Directions', style: section),
                  const SizedBox(height: 12),
                  NumberedSteps(steps),
                ],
              ],
            ),
          ),
        ],
      ),
    ));
  }
}

class _Fact extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _Fact(this.icon, this.value, this.label);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 76,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(38),
        boxShadow: const [BoxShadow(color: Color(0x2614342A), blurRadius: 10)],
      ),
      child: Column(
        children: [
          Icon(icon, size: 20, color: AppColors.primaryDark),
          const SizedBox(height: 4),
          Text(
            value,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
          ),
          Text(label, style: const TextStyle(fontSize: 9)),
        ],
      ),
    );
  }
}

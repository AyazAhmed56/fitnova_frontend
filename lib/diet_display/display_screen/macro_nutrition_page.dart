import '../../theme/app_background.dart';
import 'package:fitnova/diet_display/models/nutrition_food.dart';
import 'package:fitnova/diet_display/services/nutrition_service.dart';
import 'package:fitnova/theme/app_theme.dart';
import 'package:flutter/material.dart';

class MacroNutritionPage extends StatefulWidget {
  final String initialQuery;

  const MacroNutritionPage({super.key, required this.initialQuery});

  @override
  State<MacroNutritionPage> createState() => _MacroNutritionPageState();
}

class _MacroNutritionPageState extends State<MacroNutritionPage> {
  final NutritionService _service = NutritionService();

  final TextEditingController _searchController = TextEditingController();

  NutritionSearchResponse? _result;

  bool _loading = true;

  String? _error;

  static const List<String> _nutrients = [
    'Protein',
    'Calcium',
    'Iron',
    'Fiber',
    'Potassium',
    'Magnesium',
    'Zinc',
    'Vitamin A',
    'Vitamin C',
    'Vitamin D',
    'Vitamin B12',
    'Folate',
    'Omega 3',
    'Healthy Fats',
    'Carbohydrates',
  ];

  @override
  void initState() {
    super.initState();

    _searchController.text = widget.initialQuery;

    _search(widget.initialQuery);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ================================================================
  // SEARCH
  // ================================================================

  Future<void> _search(String query) async {
    final cleaned = query.trim();

    if (cleaned.isEmpty) return;

    FocusManager.instance.primaryFocus?.unfocus();

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await _service.searchNutrition(cleaned);

      if (!mounted) return;

      setState(() {
        _result = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;

        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void _pick(String nutrient) {
    _searchController.text = nutrient;
    _search(nutrient);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _searchController.text.trim().toLowerCase();

    return AppBackground.diet(child: Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Macro Nutrition'),
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () => _search(_searchController.text),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onSubmitted: _search,
                decoration: InputDecoration(
                  hintText: 'Search calcium, protein, iron...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: IconButton(
                    tooltip: 'Search',
                    onPressed: () => _search(_searchController.text),
                    icon: const Icon(Icons.arrow_forward_rounded),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final nutrient in _nutrients)
                    ChoiceChip(
                      label: Text(nutrient),
                      selected: selected == nutrient.toLowerCase(),
                      showCheckmark: false,
                      selectedColor: AppColors.primary,
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AppColors.border),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        color: selected == nutrient.toLowerCase()
                            ? Colors.white
                            : AppColors.ink,
                      ),
                      onSelected: (_) => _pick(nutrient),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              if (_loading)
                const _LoadingState()
              else if (_error != null)
                _ErrorState(
                  message: _error!,
                  onRetry: () => _search(_searchController.text),
                )
              else if (_result != null)
                _ResultView(result: _result!)
              else
                const _EmptyState(),
            ],
          ),
        ),
      ),
    ));
  }
}

// ====================================================================
// RESULT VIEW
// ====================================================================

class _ResultView extends StatelessWidget {
  final NutritionSearchResponse result;

  const _ResultView({required this.result});

  @override
  Widget build(BuildContext context) {
    if (result.foods.isEmpty) return const _EmptyState();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${result.nutrientName} rich foods',
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.primaryDark,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${result.foods.length} foods, values per 100 g. '
          'Tap a food for all its nutrients.',
          style: const TextStyle(fontSize: 12, color: AppColors.muted),
        ),
        const SizedBox(height: 14),
        for (final food in result.foods)
          _FoodCard(
            key: ValueKey('${result.nutrientKey}-${food.id}-${food.name}'),
            food: food,
            nutrientName: result.nutrientName,
            nutrientUnit: result.nutrientUnit,
          ),
      ],
    );
  }
}

// ====================================================================
// FOOD CARD
// ====================================================================

class _FoodCard extends StatelessWidget {
  final NutritionFood food;
  final String nutrientName;
  final String nutrientUnit;

  const _FoodCard({
    super.key,
    required this.food,
    required this.nutrientName,
    required this.nutrientUnit,
  });

  @override
  Widget build(BuildContext context) {
    final details = <(String, double?, String)>[
      ('Fiber', food.fiberG, 'g'),
      ('Calcium', food.calciumMg, 'mg'),
      ('Iron', food.ironMg, 'mg'),
      ('Magnesium', food.magnesiumMg, 'mg'),
      ('Potassium', food.potassiumMg, 'mg'),
      ('Zinc', food.zincMg, 'mg'),
      ('Vitamin A', food.vitaminAUg, 'µg'),
      ('Vitamin C', food.vitaminCMg, 'mg'),
      ('Vitamin D', food.vitaminDUg, 'µg'),
      ('Vitamin B12', food.vitaminB12Ug, 'µg'),
      ('Folate', food.folateUg, 'µg'),
      ('Omega 3', food.omega3G, 'g'),
    ].where((d) => d.$2 != null).toList();

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.white,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        title: Text(
          food.name,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_format(food.nutrientValue, nutrientUnit)} $nutrientName',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _Chip('${_format(food.calories, 'kcal')}'),
                  _Chip('Protein ${_format(food.proteinG, 'g')}'),
                  _Chip('Carbs ${_format(food.carbohydratesG, 'g')}'),
                  _Chip('Fat ${_format(food.fatG, 'g')}'),
                ],
              ),
            ],
          ),
        ),
        children: [
          const Divider(),
          if (details.isEmpty)
            const Text(
              'No further nutrient data for this food.',
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          for (final d in details)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(d.$1, style: const TextStyle(fontSize: 12.5)),
                  ),
                  Text(
                    _format(d.$2, d.$3),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          const Text(
            'Source: USDA FoodData Central',
            style: TextStyle(fontSize: 10.5, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;

  const _Chip(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.tint,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 11, color: AppColors.ink),
      ),
    );
  }
}

// ====================================================================
// LOADING STATE
// ====================================================================

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 90),

      child: Center(
        child: Column(
          children: [
            Container(
              height: 58,
              width: 58,

              decoration: BoxDecoration(
                color: Colors.white.withOpacity(.75),

                shape: BoxShape.circle,

                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(.07),
                    blurRadius: 12,
                  ),
                ],
              ),

              child: const Padding(
                padding: EdgeInsets.all(17),

                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: Color(0xFF235844),
                ),
              ),
            ),

            const SizedBox(height: 14),

            Text(
              "Finding nutrition-rich foods...",

              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ====================================================================
// ERROR STATE
// ====================================================================

class _ErrorState extends StatelessWidget {
  final String message;

  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 60),

      child: Center(
        child: Container(
          width: double.infinity,

          padding: const EdgeInsets.all(22),

          decoration: BoxDecoration(
            color: Colors.white.withOpacity(.65),

            borderRadius: BorderRadius.circular(22),

            border: Border.all(color: Colors.white.withOpacity(.8)),
          ),

          child: Column(
            children: [
              Container(
                height: 52,
                width: 52,

                decoration: const BoxDecoration(
                  color: Color(0xFFFFEEEE),
                  shape: BoxShape.circle,
                ),

                child: const Icon(
                  Icons.error_outline_rounded,
                  color: Colors.redAccent,
                  size: 27,
                ),
              ),

              const SizedBox(height: 12),

              const Text(
                "Something went wrong",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),

              const SizedBox(height: 7),

              Text(
                message,
                textAlign: TextAlign.center,

                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),

              const SizedBox(height: 16),

              FilledButton.icon(
                onPressed: onRetry,

                icon: const Icon(Icons.refresh_rounded, size: 18),

                label: const Text("Try Again"),

                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF235844),

                  foregroundColor: Colors.white,

                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),

                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ====================================================================
// EMPTY STATE
// ====================================================================

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 55),

      child: Center(
        child: Column(
          children: [
            Container(
              height: 65,
              width: 65,

              decoration: BoxDecoration(
                color: Colors.white.withOpacity(.70),

                shape: BoxShape.circle,
              ),

              child: const Icon(
                Icons.search_off_rounded,
                size: 30,
                color: Color(0xFF235844),
              ),
            ),

            const SizedBox(height: 14),

            const Text(
              "No foods found",
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1F2933),
              ),
            ),

            const SizedBox(height: 5),

            Text(
              "No foods were found for this nutrient yet.",

              textAlign: TextAlign.center,

              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
          ],
        ),
      ),
    );
  }
}

// ====================================================================
// NUMBER FORMAT
// ====================================================================

String _format(double? value, String unit) {
  if (value == null) {
    return '--';
  }

  final number = value >= 100
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  return '$number $unit';
}

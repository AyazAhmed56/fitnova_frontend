import '../services/nutrition_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_background.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../navigation/main_tab.dart';
import '../../planner_screens/diet/hair.dart';
import '../../planner_screens/diet/skin.dart';
import '../../planner_screens/meal_plan_setup.dart';
import '../../progress/analytics.dart' show waterMl;
import '../../progress/repository.dart';
import '../../progress/today_log.dart';
import '../../services/daily_log.dart';
import '../../services/supabase_service.dart';
import '../../utils/plan_data.dart';
import '../../widgets/design.dart';
import '../../widgets/tracker.dart';
import '../widgets/nutrition_search_bar.dart';
import 'dailymeal.dart';
import 'diet_view.dart';
import 'macro_nutrition_page.dart';
import 'mealreceipe.dart';
import 'shoppinglist.dart';

class DietHome extends StatefulWidget {
  const DietHome({super.key});

  @override
  State<DietHome> createState() => _DietHomeState();
}

class _DietHomeState extends State<DietHome> {
  final _service = SupabaseService();

  Map<String, dynamic>? _plan;
  bool _loading = true;
  bool _failed = false;
  ({Rows meals, Rows water, double? waterTarget})? _today;

  @override
  void initState() {
    super.initState();
    NutritionService.warmUp();
    mainTab.addListener(_onTab);
    ProgressRepository.revision.addListener(_loadToday);
    _load();
  }

  @override
  void dispose() {
    mainTab.removeListener(_onTab);
    ProgressRepository.revision.removeListener(_loadToday);
    super.dispose();
  }

  void _onTab() {
    if (mainTab.value == 1) _load();
  }

  Future<void> _loadToday() async {
    try {
      final today = await ProgressRepository.instance.todayDiet();
      if (mounted) setState(() => _today = today);
    } catch (e) {
      debugPrint('Meal log unavailable: $e');
    }
  }

  Future<void> _load() async {
    try {
      final uid = Supabase.instance.client.auth.currentUser!.id;
      await DailyLog.load();
      await _loadToday();
      final plan = await _service.getMealPlan(uid);
      if (!mounted) return;
      setState(() {
        _plan = plan != null && !_service.isPlanExpired(plan) ? plan : null;
        _loading = false;
        _failed = false;
      });
    } catch (e) {
      debugPrint('Diet load error: $e');
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _push(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const AppBackground.diet(child: Scaffold(body: Center(child: CircularProgressIndicator())));
    }
    if (_failed) {
      return AppBackground.diet(child: Scaffold(
        body: Center(
          child: TextButton(
            onPressed: _load,
            child: const Text('Could not load your meals. Tap to retry.'),
          ),
        ),
      ));
    }

    final day = todayOfMealPlan(_plan);
    final expiry = _plan == null
        ? null
        : _service.formatRemainingTime(_service.getRemainingTime(_plan!));

    return AppBackground.diet(child: Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ValueListenableBuilder<Set<String>>(
            valueListenable: DailyLog.done,
            builder: (context, done, _) => DietView(
              meals: mealsOf(day),
              dailyTarget: asMap(day['dailyTarget']),
              done: done,
              logged: _today?.meals,
              log: [
                TodayMeals(
                  meals: mealsOf(day),
                  logged: _today?.meals ?? const [],
                  onOpen: (meal) => _push(MealRecipeScreen(meal: meal)),
                ),
                TodayWater(
                  entries: _today?.water ?? const [],
                  target:
                      _today?.waterTarget ??
                      waterMl(asMap(day['dailyTarget'])['water'])?.toDouble(),
                ),
              ],
              top: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.primary, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.25),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.biotech_outlined,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'MACRO NUTRITION SEARCH',
                          style: TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 1,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    NutritionSearchBar(
                      onSearch: (query) =>
                          _push(MacroNutritionPage(initialQuery: query)),
                    ),
                  ],
                ),
              ),
              onGenerate: () => _push(const MealPlanSetup()),
              onAllMeals: () => _push(const DailyMeal()),
              more: [
                if (_plan != null) ...[
                  Text('Plan expires in $expiry', style: mutedStyle),
                  const SizedBox(height: 8),
                  LinkTile(
                    Icons.restaurant_menu,
                    '2-day meal plan',
                    () => _push(const DailyMeal()),
                  ),
                  LinkTile(
                    Icons.shopping_cart_outlined,
                    'Shopping list',
                    () => _push(const ShoppingList()),
                  ),
                ],
                LinkTile(
                  Icons.face_retouching_natural,
                  'Skin care',
                  () => _push(const SkinScreen()),
                ),
                LinkTile(
                  Icons.content_cut,
                  'Hair care',
                  () => _push(const HairScreen()),
                ),
              ],
            ),
          ),
        ),
      ),
    ));
  }
}

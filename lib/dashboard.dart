import 'package:fitnova/ai_coach/ai_coach_screen.dart';
import 'package:fitnova/diet_display/display_screen/diet_home.dart';
import 'package:fitnova/models/user_profile_model.dart';
import 'package:fitnova/services/supabase_service.dart';
import 'package:fitnova/workout_display/display_screen/workout_home.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  final SupabaseService supabase = SupabaseService();

  bool _showMeals = true;

  late Future<UserProfileModel?> _profileFuture;
  late Future<List<Map<String, dynamic>?>> _plansFuture;

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfile();
    _plansFuture = _loadPlans();
  }

  Future<List<Map<String, dynamic>?>> _loadPlans() {
    return Future.wait([
      _loadMealPlan(),
      _loadWorkoutPlan(),
    ]);
  }

  static const Color _background = Color(0xFFF7F9F5);
  static const Color _surface = Color(0xFFFFFFFF);
  static const Color _sage = Color(0xFFE8F0E5);
  static const Color _green = Color(0xFF245B47);
  static const Color _darkGreen = Color(0xFF174634);
  static const Color _text = Color(0xFF243D32);
  static const Color _muted = Color(0xFF718078);

  Future<UserProfileModel?> _loadProfile() async {
    final uid = Supabase.instance.client.auth.currentUser!.id;
    return supabase.getUserProfile(uid);
  }

  Future<Map<String, dynamic>?> _loadMealPlan() async {
    final uid = Supabase.instance.client.auth.currentUser!.id;
    return supabase.getMealPlan(uid);
  }

  Future<Map<String, dynamic>?> _loadWorkoutPlan() async {
    final uid = Supabase.instance.client.auth.currentUser!.id;
    return supabase.getWorkoutPlan(uid);
  }

  String getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  String _firstName(String fullName) {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return 'there';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  List<Map<String, dynamic>> _extractMealItems(
    Map<String, dynamic>? plan,
  ) {
    if (plan == null) return [];

    // Supports the current two-day timeline structure and the older
    // weekPlan/day/meals structure without changing the database schema.
    final possibleDayContainers = <Map<String, dynamic>>[];

    final days = _asMap(plan['days']);
    if (days.isNotEmpty) {
      final firstDay = days.values.isNotEmpty ? days.values.first : null;
      if (firstDay != null) possibleDayContainers.add(_asMap(firstDay));
    }

    for (final key in ['Day1', 'day1', 'Monday']) {
      if (plan[key] != null) {
        possibleDayContainers.add(_asMap(plan[key]));
      }
    }

    final weekPlan = _asMap(plan['weekPlan']);
    if (weekPlan.isNotEmpty) {
      final firstDay = weekPlan.values.isNotEmpty ? weekPlan.values.first : null;
      if (firstDay != null) possibleDayContainers.add(_asMap(firstDay));
    }

    for (final container in possibleDayContainers) {
      final timeline = container['timeline'];
      if (timeline is List) {
        final items = timeline
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .where((item) {
              final type = (item['type'] ?? item['mealType'] ?? '')
                  .toString()
                  .toLowerCase();
              return !type.contains('water') &&
                  !type.contains('hydration') &&
                  !type.contains('sleep') &&
                  !type.contains('wake');
            })
            .toList();
        if (items.isNotEmpty) return items.take(4).toList();
      }

      final meals = container['meals'];
      if (meals is List) {
        final items = meals
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
        if (items.isNotEmpty) return items.take(4).toList();
      }
    }

    final directMeals = plan['meals'];
    if (directMeals is List) {
      return directMeals
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .take(4)
          .toList();
    }

    return [];
  }

  String _mealTitle(Map<String, dynamic> meal) {
    return (meal['title'] ??
            meal['dish'] ??
            meal['name'] ??
            meal['mealType'] ??
            meal['type'] ??
            'Meal')
        .toString();
  }

  String _mealType(Map<String, dynamic> meal) {
    return (meal['mealType'] ?? meal['type'] ?? 'Meal').toString();
  }

  String _mealSubtitle(Map<String, dynamic> meal) {
    final time = meal['time']?.toString();
    final calories = meal['calories'];
    final parts = <String>[];
    if (time != null && time.isNotEmpty) parts.add(time);
    if (calories != null) parts.add('$calories kcal');
    if (parts.isEmpty) {
      final description = meal['description'] ?? meal['quantity'];
      return description?.toString() ?? 'View meal details';
    }
    return parts.join('  •  ');
  }

  String _formatStatus(bool exists, bool expired, String remaining) {
    if (!exists) return 'Not generated yet';
    if (expired) return 'Expired · Generate a new plan';
    return 'Active · Expires in $remaining';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: FutureBuilder<UserProfileModel?>(
          future: _profileFuture,
          builder: (context, profileSnapshot) {
            if (profileSnapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: _green),
              );
            }

            if (profileSnapshot.hasError || !profileSnapshot.hasData) {
              return _ErrorState(
                message: profileSnapshot.hasError
                    ? 'Unable to load your profile.'
                    : 'Profile not found.',
                onRetry: () => setState(() {}),
              );
            }

            final profile = profileSnapshot.data!;

            return FutureBuilder<List<Map<String, dynamic>?>>(
              future: _plansFuture,
              builder: (context, planSnapshot) {
                if (planSnapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: _green),
                  );
                }

                if (planSnapshot.hasError) {
                  return _ErrorState(
                    message: 'Unable to load your plans.',
                    onRetry: () => setState(() {}),
                  );
                }

                final mealPlan = planSnapshot.data?[0];
                final workoutPlan = planSnapshot.data?[1];

                final mealExists = mealPlan != null;
                final workoutExists = workoutPlan != null;

                final mealExpired = mealExists
                    ? supabase.isPlanExpired(mealPlan)
                    : true;
                final workoutExpired = workoutExists
                    ? supabase.isPlanExpired(workoutPlan)
                    : true;

                final mealRemaining = mealExists
                    ? supabase.formatRemainingTime(
                        supabase.getRemainingTime(mealPlan),
                      )
                    : '--';

                final workoutRemaining = workoutExists
                    ? supabase.formatRemainingTime(
                        supabase.getRemainingTime(workoutPlan),
                      )
                    : '--';

                final meals = _extractMealItems(mealPlan);

                return RefreshIndicator(
                  color: _green,
                  onRefresh: () async {
                    setState(() {
                      _profileFuture = _loadProfile();
                      _plansFuture = _loadPlans();
                    });
                    await Future.wait([_profileFuture, _plansFuture]);
                  },
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
                        sliver: SliverList(
                          delegate: SliverChildListDelegate(
                            [
                              _buildHeader(profile),
                              const SizedBox(height: 20),
                              _buildProgressCard(),
                              const SizedBox(height: 12),
                              _buildStatsRow(profile),
                              const SizedBox(height: 22),
                              _buildPlanTabs(),
                              const SizedBox(height: 12),
                              if (_showMeals)
                                _buildMealSection(
                                  meals: meals,
                                  mealExists: mealExists,
                                  mealExpired: mealExpired,
                                  mealRemaining: mealRemaining,
                                )
                              else
                                _buildWorkoutSection(
                                  workoutExists: workoutExists,
                                  workoutExpired: workoutExpired,
                                  workoutRemaining: workoutRemaining,
                                  workoutPlan: workoutPlan,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFFDCE9D7),
        elevation: 3,
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AiCoachScreen()),
          );
        },
        child: const Icon(Icons.smart_toy_rounded, color: _darkGreen),
      ),
    );
  }

  Widget _buildHeader(UserProfileModel profile) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${getGreeting()}, ${_firstName(profile.fullName)}!',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _green,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .1,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'Ready to make today count?\nSmall Steps. Big Changes.',
                style: TextStyle(
                  color: _muted,
                  height: 1.35,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          height: 38,
          width: 38,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(.85),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: const Color(0xFFE4EAE2)),
          ),
          child: IconButton(
            padding: EdgeInsets.zero,
            tooltip: 'Notifications',
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('You are all caught up!'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
            icon: const Icon(
              Icons.notifications_none_rounded,
              color: _green,
              size: 22,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProgressCard() {
    // Activity completion is not currently stored by the dashboard service.
    // Keep the visual at 0 until real daily activity tracking is connected.
    const progress = 0.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: _sage,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Daily Progress',
                  style: TextStyle(
                    color: _green,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  "You're making great\nprogress today!",
                  style: TextStyle(
                    color: _muted,
                    fontSize: 12,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 76,
            width: 76,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 7,
                    backgroundColor: Colors.white,
                    valueColor: const AlwaysStoppedAnimation(_green),
                  ),
                ),
                const Text(
                  '0%',
                  style: TextStyle(
                    color: _green,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(UserProfileModel profile) {
    return Row(
      children: [
        Expanded(
          child: _DashboardStatCard(
            title: 'Steps to\nwalk',
            value: '—',
            unit: 'steps',
            icon: Icons.directions_walk_rounded,
            showFootprints: true,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _DashboardStatCard(
            title: 'Drink\nwater',
            value: '—',
            unit: 'glasses',
            icon: Icons.water_drop_rounded,
            showWaterDrops: true,
          ),
        ),
      ],
    );
  }

  Widget _buildPlanTabs() {
    return Container(
      height: 43,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(11),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.07),
            blurRadius: 7,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _PlanTab(
              title: "Today's Meal",
              selected: _showMeals,
              onTap: () => setState(() => _showMeals = true),
            ),
          ),
          Expanded(
            child: _PlanTab(
              title: "Today's Gym",
              selected: !_showMeals,
              onTap: () => setState(() => _showMeals = false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMealSection({
    required List<Map<String, dynamic>> meals,
    required bool mealExists,
    required bool mealExpired,
    required String mealRemaining,
  }) {
    if (!mealExists || mealExpired) {
      return _EmptyPlanCard(
        icon: Icons.restaurant_menu_rounded,
        title: mealExpired && mealExists
            ? 'Your meal plan has expired'
            : 'No meal plan yet',
        subtitle: mealExpired && mealExists
            ? 'Generate a fresh personalized meal plan to continue.'
            : 'Generate your personalized meals and recipes here.',
        buttonText: 'Open Diet Plan',
        onTap: _openDiet,
      );
    }

    if (meals.isEmpty) {
      return Column(
        children: [
          _PlanStatusStrip(
            title: 'Meal plan active',
            subtitle: 'Expires in $mealRemaining',
            color: _green,
          ),
          const SizedBox(height: 10),
          _EmptyPlanCard(
            icon: Icons.menu_book_rounded,
            title: 'Your meal plan is ready',
            subtitle: 'Open your diet plan to see meals and recipes.',
            buttonText: 'View Meal Plan',
            onTap: _openDiet,
          ),
        ],
      );
    }

    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _openDiet,
            child: const Text(
              'View all',
              style: TextStyle(
                color: _green,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        ...meals.map(
          (meal) => Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: _MealTile(
              title: _mealTitle(meal),
              type: _mealType(meal),
              subtitle: _mealSubtitle(meal),
              imageUrl: (meal['imageUrl'] ?? meal['image_url'])?.toString(),
              onTap: _openDiet,
            ),
          ),
        ),
        _PlanStatusStrip(
          title: 'Meal plan active',
          subtitle: 'Expires in $mealRemaining',
          color: _green,
        ),
      ],
    );
  }

  Widget _buildWorkoutSection({
    required bool workoutExists,
    required bool workoutExpired,
    required String workoutRemaining,
    required Map<String, dynamic>? workoutPlan,
  }) {
    if (!workoutExists || workoutExpired) {
      return _EmptyPlanCard(
        icon: Icons.fitness_center_rounded,
        title: workoutExpired && workoutExists
            ? 'Your workout plan has expired'
            : 'No workout plan yet',
        subtitle: workoutExpired && workoutExists
            ? 'Generate a new workout schedule to continue.'
            : 'Your personalized gym schedule will appear here.',
        buttonText: 'Open Workout Plan',
        onTap: _openWorkout,
      );
    }

    final days = _asMap(workoutPlan?['days']);
    final dayNames = days.keys.take(3).toList();

    return Column(
      children: [
        _PlanStatusStrip(
          title: 'Workout plan active',
          subtitle: 'Expires in $workoutRemaining',
          color: _green,
        ),
        const SizedBox(height: 10),
        if (dayNames.isNotEmpty)
          ...dayNames.map((day) {
            final dayData = _asMap(days[day]);
            final focus = (dayData['focus'] ??
                    dayData['title'] ??
                    dayData['name'] ??
                    'Workout session')
                .toString();
            return Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: _WorkoutTile(
                title: day,
                subtitle: focus,
                onTap: _openWorkout,
              ),
            );
          })
        else
          _WorkoutTile(
            title: "Today's workout",
            subtitle: 'Your workout schedule is ready',
            onTap: _openWorkout,
          ),
        const SizedBox(height: 4),
        _OpenPlanButton(
          title: 'View Workout Plan',
          onTap: _openWorkout,
        ),
      ],
    );
  }

  void _openDiet() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const DietHome()),
    );
  }

  void _openWorkout() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const WorkoutHome()),
    );
  }
}

class _DashboardStatCard extends StatelessWidget {
  final String title;
  final String value;
  final String unit;
  final IconData icon;
  final bool showFootprints;
  final bool showWaterDrops;

  const _DashboardStatCard({
    required this.title,
    required this.value,
    required this.unit,
    required this.icon,
    this.showFootprints = false,
    this.showWaterDrops = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 91),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFE8EDE7)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.07),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: _DashboardState._text,
                    fontSize: 12,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      value,
                      style: const TextStyle(
                        color: _DashboardState._green,
                        fontSize: 22,
                        height: 1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        unit,
                        style: const TextStyle(
                          color: _DashboardState._muted,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (showFootprints)
            const _FootprintsIcon(
              color: _DashboardState._green,
              size: 25,
            )
          else if (showWaterDrops)
            const _WaterDropsIcon(
              color: _DashboardState._green,
              size: 27,
            )
          else
            Icon(
              icon,
              color: _DashboardState._green,
              size: 22,
            ),
        ],
      ),
    );
  }
}



class _FootprintsIcon extends StatelessWidget {
  final Color color;
  final double size;

  const _FootprintsIcon({
    required this.color,
    this.size = 25,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _FootprintsPainter(color),
      ),
    );
  }
}

class _FootprintsPainter extends CustomPainter {
  final Color color;

  const _FootprintsPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Each footprint has a solid sole and four bold toe pads.
    void drawFootprint({
      required Offset center,
      required double rotation,
      required double scale,
    }) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(rotation);
      canvas.scale(scale);

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(0, size.height * .035),
            width: size.width * .31,
            height: size.height * .53,
          ),
          Radius.circular(size.width * .15),
        ),
        paint,
      );

      canvas.drawCircle(
        Offset(-size.width * .13, -size.height * .29),
        size.width * .075,
        paint,
      );
      canvas.drawCircle(
        Offset(-size.width * .045, -size.height * .35),
        size.width * .078,
        paint,
      );
      canvas.drawCircle(
        Offset(size.width * .055, -size.height * .34),
        size.width * .075,
        paint,
      );
      canvas.drawCircle(
        Offset(size.width * .14, -size.height * .27),
        size.width * .065,
        paint,
      );

      canvas.restore();
    }

    drawFootprint(
      center: Offset(size.width * .31, size.height * .66),
      rotation: -.25,
      scale: .88,
    );
    drawFootprint(
      center: Offset(size.width * .72, size.height * .39),
      rotation: .25,
      scale: .88,
    );
  }

  @override
  bool shouldRepaint(covariant _FootprintsPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class _WaterDropsIcon extends StatelessWidget {
  final Color color;
  final double size;

  const _WaterDropsIcon({
    required this.color,
    this.size = 27,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _WaterDropsPainter(color),
      ),
    );
  }
}

class _WaterDropsPainter extends CustomPainter {
  final Color color;

  const _WaterDropsPainter(this.color);

  void _drawDrop(Canvas canvas, Paint paint, Offset center, double radius) {
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..cubicTo(
        center.dx - radius * .22,
        center.dy - radius * .45,
        center.dx - radius,
        center.dy + radius * .28,
        center.dx - radius * .78,
        center.dy + radius * .70,
      )
      ..cubicTo(
        center.dx - radius * .55,
        center.dy + radius * 1.15,
        center.dx + radius * .55,
        center.dy + radius * 1.15,
        center.dx + radius * .78,
        center.dy + radius * .70,
      )
      ..cubicTo(
        center.dx + radius,
        center.dy + radius * .28,
        center.dx + radius * .22,
        center.dy - radius * .45,
        center.dx,
        center.dy - radius,
      )
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Three solid droplets replace the bottle illustration.
    _drawDrop(
      canvas,
      paint,
      Offset(size.width * .50, size.height * .34),
      size.width * .22,
    );
    _drawDrop(
      canvas,
      paint,
      Offset(size.width * .22, size.height * .65),
      size.width * .16,
    );
    _drawDrop(
      canvas,
      paint,
      Offset(size.width * .78, size.height * .65),
      size.width * .16,
    );
  }

  @override
  bool shouldRepaint(covariant _WaterDropsPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class _PlanTab extends StatelessWidget {
  final String title;
  final bool selected;
  final VoidCallback onTap;

  const _PlanTab({
    required this.title,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? _DashboardState._green : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Center(
          child: Text(
            title,
            style: TextStyle(
              color: selected ? Colors.white : _DashboardState._green,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _MealTile extends StatelessWidget {
  final String title;
  final String type;
  final String subtitle;
  final String? imageUrl;
  final VoidCallback onTap;

  const _MealTile({
    required this.title,
    required this.type,
    required this.subtitle,
    required this.imageUrl,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl != null && imageUrl!.startsWith('http');

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE8EDE7)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(.06),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: SizedBox(
                  height: 58,
                  width: 68,
                  child: hasImage
                      ? Image.network(
                          imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _mealPlaceholder(),
                        )
                      : _mealPlaceholder(),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      type.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _DashboardState._green,
                        fontSize: 9,
                        letterSpacing: .7,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _DashboardState._text,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _DashboardState._muted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: _DashboardState._green,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mealPlaceholder() {
    return Container(
      color: const Color(0xFFE8F0E5),
      child: const Icon(
        Icons.restaurant_rounded,
        color: _DashboardState._green,
        size: 27,
      ),
    );
  }
}

class _WorkoutTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _WorkoutTile({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE8EDE7)),
          ),
          child: Row(
            children: [
              Container(
                height: 46,
                width: 46,
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F0E5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.fitness_center_rounded,
                  color: _DashboardState._green,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: _DashboardState._green,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _DashboardState._muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: _DashboardState._green,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanStatusStrip extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color color;

  const _PlanStatusStrip({
    required this.title,
    required this.subtitle,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F0E5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_rounded, color: color, size: 17),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            subtitle,
            style: const TextStyle(
              color: _DashboardState._muted,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyPlanCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String buttonText;
  final VoidCallback onTap;

  const _EmptyPlanCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.buttonText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE8EDE7)),
      ),
      child: Column(
        children: [
          Container(
            height: 48,
            width: 48,
            decoration: const BoxDecoration(
              color: Color(0xFFE8F0E5),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: _DashboardState._green),
          ),
          const SizedBox(height: 11),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _DashboardState._text,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _DashboardState._muted,
              fontSize: 11,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 13),
          _OpenPlanButton(title: buttonText, onTap: onTap),
        ],
      ),
    );
  }
}

class _OpenPlanButton extends StatelessWidget {
  final String title;
  final VoidCallback onTap;

  const _OpenPlanButton({
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 39,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: _DashboardState._green,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9),
          ),
        ),
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: _DashboardState._green,
              size: 42,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _DashboardState._text),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: onRetry,
              child: const Text(
                'Try again',
                style: TextStyle(color: _DashboardState._green),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import '../../utils/pdf_report.dart';
import '../../theme/app_background.dart';
import '../../theme/app_theme.dart';
import '../widgets/meal_image.dart';
import 'dart:ui';
import 'package:fitnova/diet_display/display_screen/mealreceipe.dart';
import 'package:fitnova/services/supabase_service.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DailyMeal extends StatefulWidget {
  const DailyMeal({super.key});

  @override
  State<DailyMeal> createState() => _DailyMealState();
}

class _DailyMealState extends State<DailyMeal> {
  String selectedDay = "Day1";

  Future<Map<String, dynamic>?> _loadMealPlan() async {
    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) {
      return null;
    }

    return await SupabaseService().getMealPlan(user.id);
  }

  Future<void> generateDayPdf(
    String dayName,
    Map<String, dynamic> day,
    List<Map<String, dynamic>> timeline,
  ) async {
    final target = Map<String, dynamic>.from(day["dailyTarget"] ?? {});

    await Printing.sharePdf(
      bytes: await buildDietPlanPdf(dayName, target, timeline),
      filename: "$dayName-diet-plan.pdf",
    );
  }

  // bool isMealType(String type) {
  //   return [
  //     "Breakfast",
  //     "Lunch",
  //     "Snack",
  //     "Dinner",
  //     "Pre-Workout",
  //     "Post-Workout",
  //     "Post-Workout/Dinner",
  //     "Wake Up",
  //     "Hydration",
  //     "Fruit",
  //     "Workout",
  //     "Sleep",
  //   ].contains(type);
  // }

  // Widget buildTargetCard(String title, String value, IconData icon) {
  //   return Container(
  //     width: 150,
  //     padding: const EdgeInsets.all(12),

  //     decoration: BoxDecoration(
  //       color: Colors.white,
  //       borderRadius: BorderRadius.circular(16),
  //     ),

  //     child: Column(
  //       children: [
  //         Icon(icon, color: const Color(0xFF235844)),

  //         const SizedBox(height: 8),

  //         Text(
  //           value,
  //           textAlign: TextAlign.center,

  //           style: const TextStyle(fontWeight: FontWeight.bold),
  //         ),

  //         const SizedBox(height: 4),

  //         Text(title),
  //       ],
  //     ),
  //   );
  // }

  IconData getTimelineIcon(String type) {
    switch (type) {
      case "Wake Up":
        return Icons.wb_sunny;

      case "Hydration":
        return Icons.water_drop;

      case "Pre Workout":
        return Icons.fitness_center;

      case "Workout":
        return Icons.sports_gymnastics;

      case "Post Workout":
        return Icons.local_drink;

      case "Breakfast":
      case "Lunch":
      case "Snack":
      case "Dinner":
        return Icons.restaurant;

      case "Sleep":
        return Icons.bed;

      default:
        return Icons.schedule;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9F5),
      ),
      child: AppBackground.diet(child: Scaffold(

        appBar: AppBar(
          centerTitle: true,
          title: const Text("Fitness Schedule"),
        ),

        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final sw = constraints.maxWidth;
              final sh = constraints.maxHeight;

              return FutureBuilder<Map<String, dynamic>?>(
                future: _loadMealPlan(),

                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (!snapshot.hasData || snapshot.data == null) {
                    return const Center(child: Text("No Plan Found"));
                  }

                  final plan = snapshot.data!;

                  final supabase = SupabaseService();

                  final expired = supabase.isPlanExpired(plan);

                  final remainingTime = supabase.formatRemainingTime(
                    supabase.getRemainingTime(plan),
                  );

                  if (expired) {
                    return Padding(
                      padding: EdgeInsets.all(sw * .06),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.timer_off_rounded,
                              color: AppColors.primary,
                              size: sw * .22,
                            ),

                            SizedBox(height: sh * .03),

                            Text(
                              "Your 2-Day Plan Has Expired",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: sw * .06,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            SizedBox(height: sh * .015),

                            Text(
                              "Generate a new AI plan to continue your fitness journey.",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: sw * .04,
                              ),
                            ),

                            SizedBox(height: sh * .04),

                            SizedBox(
                              width: double.infinity,
                              height: sh * .065,

                              child: ElevatedButton.icon(
                                icon: const Icon(Icons.refresh),

                                label: const Text("Generate New Plan"),

                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF235844),
                                  foregroundColor: Colors.white,
                                ),

                                onPressed: () async {
                                  final user =
                                      Supabase.instance.client.auth.currentUser;

                                  if (user == null) return;

                                  await SupabaseService().generateAndSavePlans(
                                    user.id,
                                  );

                                  if (!mounted) return;

                                  setState(() {});
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final days = Map<String, dynamic>.from(plan["days"] ?? {});

                  final day = Map<String, dynamic>.from(
                    days[selectedDay] ?? {},
                  );

                  // final dailyTarget = Map<String, dynamic>.from(
                  //   day["dailyTarget"] ?? {},
                  // );

                  final timeline = List<Map<String, dynamic>>.from(
                    day["timeline"] ?? [],
                  );

                  print("Timeline Length: ${timeline.length}");

                  for (final item in timeline) {
                    print(item);
                  }

                  // final skin = Map<String, dynamic>.from(day["skinCare"] ?? {});

                  // final hair = Map<String, dynamic>.from(day["hairCare"] ?? {});

                  return Padding(
                    padding: EdgeInsets.all(sw * 0.02),

                    child: Column(
                      children: [
                        Container(
                          margin: EdgeInsets.only(bottom: sh * .02),

                          padding: EdgeInsets.symmetric(
                            horizontal: sw * .04,
                            vertical: sh * .012,
                          ),

                          decoration: BoxDecoration(
                            color: Colors.green.shade50,

                            borderRadius: BorderRadius.circular(30),

                            border: Border.all(color: Colors.green),
                          ),

                          child: Row(
                            mainAxisSize: MainAxisSize.min,

                            children: [
                              const Icon(Icons.timer, color: Colors.green),

                              SizedBox(width: sw * .02),

                              Text(
                                "Expires in $remainingTime",
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1F2933),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: selectedDay == "Day1"
                                      ? Colors.white
                                      : const Color(0xFF0F271C),
                                  padding: EdgeInsets.symmetric(
                                    vertical: sh * 0.015,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      sw * 0.02,
                                    ),
                                  ),
                                ),

                                onPressed: () {
                                  setState(() {
                                    selectedDay = "Day1";
                                  });
                                },

                                child: Text(
                                  "Day 1",
                                  style: TextStyle(
                                    fontSize: sw * 0.035,
                                    color: selectedDay == "Day1"
                                        ? Colors.black
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            ),

                            SizedBox(width: sw * 0.01),

                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: selectedDay == "Day2"
                                      ? Colors.white
                                      : const Color(0xFF0F271C),
                                  padding: EdgeInsets.symmetric(
                                    vertical: sh * 0.015,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      sw * 0.02,
                                    ),
                                  ),
                                ),

                                onPressed: () {
                                  setState(() {
                                    selectedDay = "Day2";
                                  });
                                },

                                child: Text(
                                  "Day 2",
                                  style: TextStyle(
                                    fontSize: sw * 0.035,
                                    color: selectedDay == "Day2"
                                        ? Colors.black
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            ),

                            SizedBox(width: sw * 0.01),

                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0F271C),
                                  padding: EdgeInsets.symmetric(
                                    vertical: sh * 0.015,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      sw * 0.02,
                                    ),
                                  ),
                                ),

                                onPressed: () async {
                                  await generateDayPdf(
                                    selectedDay,
                                    day,
                                    timeline,
                                  );
                                },

                                // icon: const Icon(Icons.picture_as_pdf),
                                icon: const Icon(
                                  Icons.picture_as_pdf,
                                  color: Colors.white,
                                ),

                                label: Text(
                                  "PDF",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: sw * .034,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        SizedBox(height: sh * 0.02),

                        // SizedBox(height: sh * 0.02),
                        Expanded(
                          child: ListView.builder(
                            padding: EdgeInsets.only(bottom: sh * .03),
                            itemCount: timeline.length,
                            itemBuilder: (context, index) {
                              final item = timeline[index];

                              return Padding(
                                padding: EdgeInsets.only(bottom: sh * .02),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(28),
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      PageRouteBuilder(
                                        pageBuilder: (_, __, ___) =>
                                            MealRecipeScreen(meal: item),
                                        transitionDuration: Duration.zero,
                                        reverseTransitionDuration:
                                            Duration.zero,
                                      ),
                                    );
                                  },
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(28),
                                    child: BackdropFilter(
                                      filter: ImageFilter.blur(
                                        sigmaX: 18,
                                        sigmaY: 18,
                                      ),
                                      child: Container(
                                        padding: EdgeInsets.all(sw * .045),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            28,
                                          ),
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              Colors.white.withOpacity(.30),
                                              Colors.white.withOpacity(.12),
                                            ],
                                          ),
                                          border: Border.all(
                                            color: Colors.white.withOpacity(
                                              .35,
                                            ),
                                            width: 1.2,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withOpacity(
                                                .08,
                                              ),
                                              blurRadius: 25,
                                              spreadRadius: 2,
                                              offset: const Offset(0, 12),
                                            ),
                                          ],
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            MealImage(
                                              url: item["imageUrl"]?.toString(),
                                              size: sw * .18,
                                              fallback: Container(
                                              height: sw * .14,
                                              width: sw * .14,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                gradient: const LinearGradient(
                                                  colors: [
                                                    Color(0xFF235844),
                                                    Color(0xFF14342A),
                                                  ],
                                                ),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: const Color(
                                                      0xFF235844,
                                                    ).withOpacity(.35),
                                                    blurRadius: 15,
                                                  ),
                                                ],
                                              ),
                                              child: Icon(
                                                getTimelineIcon(
                                                  item["type"] ?? "",
                                                ),
                                                color: Colors.white,
                                                size: sw * .06,
                                              ),
                                            ),
                                            ),

                                            SizedBox(width: sw * .04),

                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          item["type"] ?? "",
                                                          style: TextStyle(
                                                            fontSize: sw * .043,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            color: const Color(
                                                              0xFF1F2933,
                                                            ),
                                                          ),
                                                        ),
                                                      ),

                                                      Container(
                                                        padding:
                                                            EdgeInsets.symmetric(
                                                              horizontal:
                                                                  sw * .025,
                                                              vertical:
                                                                  sh * .004,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color: const Color(
                                                            0xFF235844,
                                                          ).withOpacity(.12),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                20,
                                                              ),
                                                        ),
                                                        child: Text(
                                                          item["time"] ?? "",
                                                          style: TextStyle(
                                                            color: const Color(
                                                              0xFF6B7280,
                                                            ),
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            fontSize: sw * .03,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),

                                                  SizedBox(height: sh * .015),

                                                  Text(
                                                    item["title"] ?? "",
                                                    style: TextStyle(
                                                      fontSize: sw * .038,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color: Colors.black87,
                                                      height: 1.4,
                                                    ),
                                                  ),

                                                  if ((item["calories"] ?? "")
                                                      .toString()
                                                      .isNotEmpty) ...[
                                                    SizedBox(height: sh * .018),

                                                    Wrap(
                                                      spacing: 10,
                                                      runSpacing: 8,
                                                      children: [
                                                        Container(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 14,
                                                                vertical: 8,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            color: Colors.white
                                                                .withOpacity(
                                                                  .18,
                                                                ),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  30,
                                                                ),
                                                            border: Border.all(
                                                              color: Colors
                                                                  .white
                                                                  .withOpacity(
                                                                    .35,
                                                                  ),
                                                            ),
                                                          ),
                                                          child: Text(
                                                            "🔥 ${item["calories"]}",
                                                            style:
                                                                const TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  color: Color(
                                                                    0xFF6B7280,
                                                                  ),
                                                                ),
                                                          ),
                                                        ),

                                                        Container(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 14,
                                                                vertical: 8,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            color: Colors.white
                                                                .withOpacity(
                                                                  .18,
                                                                ),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  30,
                                                                ),
                                                            border: Border.all(
                                                              color: Colors
                                                                  .white
                                                                  .withOpacity(
                                                                    .35,
                                                                  ),
                                                            ),
                                                          ),
                                                          child: Text(
                                                            "💪 ${item["protein"]}",
                                                            style:
                                                                const TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  color: Color(
                                                                    0xFF6B7280,
                                                                  ),
                                                                ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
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
      )),
    );
  }
}

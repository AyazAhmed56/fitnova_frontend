import '../theme/app_theme.dart';
import '../theme/app_background.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fitnova/models/user_profile_model.dart';
import 'package:fitnova/services/supabase_service.dart';

class DietPreferencesScreen extends StatefulWidget {
  const DietPreferencesScreen({super.key});

  @override
  State<DietPreferencesScreen> createState() => _DietPreferencesScreenState();
}

class _DietPreferencesScreenState extends State<DietPreferencesScreen> {
  final SupabaseService _supabaseService = SupabaseService();

  UserProfileModel? profile;

  bool isLoading = true;
  bool isSaving = false;

  final allergiesController = TextEditingController();
  final commentsController = TextEditingController();
  final mealsController = TextEditingController();
  final budgetController = TextEditingController();

  List<String> selectedDiet = [];

  final List<String> dietOptions = [
    "Vegetarian",
    "Vegan",
    "Eggetarian",
    "Non-Vegetarian",
    "Jain",
    "Gluten Free",
    "Dairy Free",
    "Low Carb",
    "Low Fat",
    "High Protein",
    "Keto",
    "Pescatarian",
  ];

  @override
  void initState() {
    super.initState();
    loadDietData();
  }

  Future<void> loadDietData() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;

      if (user == null) {
        setState(() {
          isLoading = false;
        });
        return;
      }

      final data = await _supabaseService.getUserProfile(user.id);

      if (data != null) {
        profile = data;

        selectedDiet = List<String>.from(
          data.dietaryPreferences,
        ).where((diet) => diet.trim() != "No Preference").toList();

        allergiesController.text = data.allergies;
        commentsController.text = data.comments;
        mealsController.text = data.mealsPerDay;
        budgetController.text = data.budget;
      }
    } catch (e) {
      debugPrint("Diet preference loading error: $e");
    }

    if (mounted) {
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> updateDietPreferences() async {
    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) return;

    setState(() => isSaving = true);

    try {
      await _supabaseService.updateProfileFields(user.id, {
        // Supabase column is TEXT[]
        'dietary_preferences': selectedDiet,

        'allergies': allergiesController.text.trim(),
        'comments': commentsController.text.trim(),
        'meals_per_day': mealsController.text.trim(),
        'budget': budgetController.text.trim(),
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Diet preferences updated successfully.'),
          backgroundColor: AppColors.primary,
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update diet preferences.\n$e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: AppColors.card,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: Color(0xFF6B7280),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const AppBackground.diet(child: Scaffold(body: Center(child: CircularProgressIndicator())));
    }

    return AppBackground.diet(child: Scaffold(
      appBar: AppBar(title: const Text("Diet Preferences"), centerTitle: true),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle("Diet Type"),

              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: dietOptions.map((diet) {
                  final selected = selectedDiet.contains(diet);

                  return FilterChip(
                    label: Text(diet),
                    selected: selected,
                    selectedColor: const Color(0xFFCFE8DD),
                    checkmarkColor: AppColors.primary,

                    onSelected: (value) {
                      setState(() {
                        if (value) {
                          if (!selectedDiet.contains(diet)) {
                            selectedDiet.add(diet);
                          }
                        } else {
                          selectedDiet.remove(diet);
                        }
                      });
                    },
                  );
                }).toList(),
              ),

              const SizedBox(height: 20),

              _sectionTitle("Food Restrictions"),

              _field(allergiesController, "Allergies"),

              _field(
                commentsController,
                "Additional Food Preferences / Comments",
              ),

              _sectionTitle("Meal Settings"),

              _field(
                mealsController,
                "Meals Per Day",
                keyboardType: TextInputType.number,
              ),

              _field(budgetController, "Daily / Weekly Food Budget"),

              const SizedBox(height: 15),

              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F3EE),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, color: AppColors.primary),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        "These preferences are used when FitNova generates your personalized meal plan.",
                        style: TextStyle(color: Color(0xFF6B7280)),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 25),

              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: isSaving ? null : updateDietPreferences,

                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),

                  child: isSaving
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          "Update Diet Preferences",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    ));
  }

  @override
  void dispose() {
    allergiesController.dispose();
    commentsController.dispose();
    mealsController.dispose();
    budgetController.dispose();

    super.dispose();
  }
}

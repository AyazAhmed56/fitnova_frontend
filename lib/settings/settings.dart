import '../theme/app_background.dart';
import 'package:fitnova/settings/body_profile.dart';
import 'package:fitnova/settings/daily_routine.dart';
import 'package:fitnova/settings/diet_preferences.dart';
import 'package:fitnova/settings/skin_hair.dart';
import 'package:fitnova/settings/workout_preferences.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fitnova/settings/editprofile.dart';
import 'package:fitnova/settings/mygoals.dart';
import 'package:fitnova/settings/myplan.dart';
import 'package:fitnova/login.dart';

import 'package:fitnova/models/user_profile_model.dart';
import 'package:fitnova/services/supabase_service.dart';
import 'package:fitnova/services/auth_service.dart';
import 'package:fitnova/services/profile_photo.dart';
import 'package:fitnova/theme/app_theme.dart';
import 'package:fitnova/widgets/generating_screen.dart';

class Settings extends StatefulWidget {
  const Settings({super.key});

  @override
  State<Settings> createState() => _SettingsState();
}

class _SettingsState extends State<Settings> {
  Color get primary => AppColors.primary;

  bool generatingBoth = false;
  bool generatingMeal = false;
  bool generatingWorkout = false;

  Future<void> _openPage(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));

    if (mounted) {
      setState(() {});
    }
  }

  // ============================================================
  // GENERATE BOTH
  // ============================================================

  Future<void> _generateBoth(String userId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Generate New Plans"),
          content: const Text(
            "This will generate a new diet plan and workout plan. "
            "Your current plans will be replaced.",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text("Generate"),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    final result = await runWithGame(
      context,
      kind: 'meal and workout',
      task: () => SupabaseService().generateAndSavePlans(userId),
    );
    if (!mounted) return;
    if (result != true) _showMessage("Failed to generate plans.", Colors.red);
  }

  // ============================================================
  // GENERATE MEAL
  // ============================================================

  Future<void> _generateMealPlan(String userId) async {
    final result = await runWithGame(
      context,
      kind: 'meal',
      task: () => SupabaseService().generateAndSaveMealPlan(userId),
    );
    if (!mounted) return;
    if (result != true) {
      _showMessage("Failed to generate meal plan.", Colors.red);
    }
  }

  // ============================================================
  // GENERATE WORKOUT
  // ============================================================

  Future<void> _generateWorkoutPlan(String userId) async {
    final result = await runWithGame(
      context,
      kind: 'workout',
      task: () => SupabaseService().generateAndSaveWorkoutPlan(userId),
    );
    if (!mounted) return;
    if (result != true) {
      debugPrint('Workout generation error: $result');
      _showMessage("Failed to generate workout plan. Please try again.", Colors.red);
    }
  }

  void _showMessage(String message, Color color) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  // ============================================================
  // LOGOUT
  // ============================================================

  Future<void> _logout() async {
    await Supabase.instance.client.auth.signOut();

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  // ============================================================
  // SETTING CARD
  // ============================================================

  Widget _settingCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool enabled = true,
  }) {
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: AppColors.glow,
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.tint,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, color: primary, size: 21),
                ),

                const SizedBox(width: 13),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),

                      const SizedBox(height: 3),

                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),

                Icon(
                  Icons.chevron_right,
                  color: AppColors.muted,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, top: 12, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          color: AppColors.muted,
          letterSpacing: 0.8,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  // ============================================================
  // PLAN GENERATOR CARD
  // ============================================================

  Widget _planGeneratorCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
    required bool loading,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [AppColors.tint, AppColors.card]),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: loading ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: AppColors.onPrimary),
              ),

              const SizedBox(width: 13),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),

              if (loading)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(Icons.arrow_forward_ios, size: 15, color: primary),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // THEME, PHOTO, PASSWORD
  // ============================================================

  Widget _themePicker() {
    const looks = [
      (AppLook.light, Icons.light_mode_rounded, 'Light'),
      (AppLook.dark, Icons.dark_mode_rounded, 'Dark'),
      (AppLook.neon, Icons.bolt_rounded, 'Neon'),
    ];
    return Row(
      children: [
        for (final l in looks)
          Expanded(
            child: GestureDetector(
              onTap: () => LookController.set(l.$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: EdgeInsets.only(right: l.$1 == AppLook.neon ? 0 : 10),
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: AppColors.look == l.$1
                      ? AppColors.primary
                      : AppColors.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.look == l.$1
                        ? AppColors.primary
                        : AppColors.border,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      l.$2,
                      color: AppColors.look == l.$1
                          ? AppColors.onPrimary
                          : AppColors.muted,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l.$3,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.look == l.$1
                            ? AppColors.onPrimary
                            : AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _photoMenu() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            if (!kIsWeb)
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Take a photo'),
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Remove photo'),
              onTap: () => Navigator.pop(ctx, 'remove'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'remove') {
      await ProfilePhoto.remove();
    } else {
      final ok = await ProfilePhoto.pickAndUpload(
        context,
        source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
      );
      if (ok && mounted) _showMessage('Profile photo updated.', AppColors.primary);
    }
  }

  Future<void> _changePassword() async {
    final first = TextEditingController();
    final second = TextEditingController();
    String? error;
    bool busy = false;
    final done = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Change password'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: first,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New password'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: second,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm new password',
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    error!,
                    style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (first.text.length < 6) {
                        setLocal(() => error = 'Use at least 6 characters.');
                        return;
                      }
                      if (first.text != second.text) {
                        setLocal(() => error = 'Passwords do not match.');
                        return;
                      }
                      setLocal(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await AuthService().setNewPassword(first.text);
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setLocal(() {
                          busy = false;
                          error = 'Could not update the password. Sign in again and retry.';
                        });
                      }
                    },
              child: Text(busy ? 'Saving…' : 'Update'),
            ),
          ],
        ),
      ),
    );
    first.dispose();
    second.dispose();
    if (done == true && mounted) {
      _showMessage('Password updated.', AppColors.primary);
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) {
      return const AppBackground.main(child: Scaffold(body: Center(child: Text("User not logged in"))));
    }

    return AppBackground.main(child: Scaffold(

      appBar: AppBar(
        title: const Text(
          "Settings",
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
        elevation: 0,
      ),

      body: FutureBuilder<UserProfileModel?>(
        future: SupabaseService().getUserProfile(user.id),

        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator(color: primary));
          }

          if (snapshot.hasError) {
            return const Center(child: Text("Unable to load profile"));
          }

          final profile = snapshot.data;

          if (profile == null) {
            return const Center(child: Text("Profile not found"));
          }

          return SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final sw = constraints.maxWidth > 600
                    ? 600.0
                    : constraints.maxWidth;

                return Center(
                  child: SizedBox(
                    width: sw,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(15, 5, 15, 30),

                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // ==================================================
                          // PROFILE HEADER
                          // ==================================================
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: AppColors.hero,
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Row(
                              children: [
                                ProfileAvatar(
                                  radius: 32,
                                  editBadge: true,
                                  onTap: _photoMenu,
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        "Your Profile",
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 11,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        profile.fullName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 19,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        profile.goal.isEmpty
                                            ? "Fitness profile"
                                            : profile.goal,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          _sectionTitle("APPEARANCE"),
                          _themePicker(),

                          // ==================================================
                          // PROFILE & GOALS
                          // ==================================================
                          _sectionTitle("PROFILE & GOALS"),

                          _settingCard(
                            icon: Icons.person_outline,
                            title: "Edit Profile",
                            subtitle:
                                "${profile.age} years • ${profile.gender} • ${profile.weight} kg",
                            onTap: () => _openPage(const EditProfileScreen()),
                          ),

                          _settingCard(
                            icon: Icons.flag_outlined,
                            title: "My Goals",
                            subtitle: profile.goal.isEmpty
                                ? "Set your fitness goal"
                                : profile.goal,
                            onTap: () => _openPage(const MyGoalsScreen()),
                          ),

                          // ==================================================
                          // DIET & NUTRITION
                          // ==================================================
                          _sectionTitle("DIET & NUTRITION"),

                          _settingCard(
                            icon: Icons.restaurant_menu,
                            title: "Diet Preferences",
                            subtitle: profile.dietaryPreferences.isEmpty
                                ? "No preferences selected"
                                : profile.dietaryPreferences.join(", "),
                            onTap: () =>
                                _openPage(const DietPreferencesScreen()),
                          ),

                          _settingCard(
                            icon: Icons.schedule,
                            title: "Daily Routine",
                            subtitle:
                                "Wake ${profile.wakeUp} • Sleep ${profile.sleepHours}",
                            onTap: () => _openPage(const DailyRoutineScreen()),
                          ),

                          // ==================================================
                          // WORKOUT
                          // ==================================================
                          _sectionTitle("WORKOUT"),

                          _settingCard(
                            icon: Icons.fitness_center,
                            title: "Workout Preferences & Schedules",
                            subtitle: profile.workoutPrefer.isEmpty
                                ? "Not configured"
                                : profile.workoutPrefer,
                            onTap: () =>
                                _openPage(const WorkoutPreferencesScreen()),
                          ),

                          // ==================================================
                          // BODY & APPEARANCE
                          // ==================================================
                          _sectionTitle("BODY & APPEARANCE"),

                          _settingCard(
                            icon: Icons.accessibility_new,
                            title: "Body Profile",
                            subtitle:
                                "${profile.bodyType} • ${profile.bodyGoal}",
                            onTap: () => _openPage(const BodyProfileScreen()),
                          ),

                          _settingCard(
                            icon: Icons.face_retouching_natural,
                            title: "Skin & Hair",
                            subtitle:
                                "${profile.skinTone} • ${profile.hairType}",
                            onTap: () => _openPage(const SkinHairScreen()),
                          ),

                          // ==================================================
                          // PLANS
                          // ==================================================
                          _sectionTitle("PLANS"),

                          _settingCard(
                            icon: Icons.menu_book_outlined,
                            title: "My Plan",
                            subtitle: "View your current plans",
                            onTap: () => _openPage(const MyPlanScreen()),
                          ),

                          const SizedBox(height: 4),

                          _planGeneratorCard(
                            title: "Generate Meal Plan",
                            subtitle: "Create a new personalized diet plan",
                            icon: Icons.restaurant,
                            loading: generatingMeal,
                            onTap: () => _generateMealPlan(user.id),
                          ),

                          _planGeneratorCard(
                            title: "Generate Workout Plan",
                            subtitle: "Create a new personalized workout plan",
                            icon: Icons.fitness_center,
                            loading: generatingWorkout,
                            onTap: () => _generateWorkoutPlan(user.id),
                          ),

                          _planGeneratorCard(
                            title: "Generate New Plan",
                            subtitle: "Generate both diet and workout plans",
                            icon: Icons.auto_awesome,
                            loading: generatingBoth,
                            onTap: () => _generateBoth(user.id),
                          ),

                          // ==================================================
                          // ACCOUNT
                          // ==================================================
                          _sectionTitle("ACCOUNT"),

                          _settingCard(
                            icon: Icons.lock_outline,
                            title: "Change Password",
                            subtitle: "Update your sign-in password",
                            onTap: _changePassword,
                          ),

                          _settingCard(
                            icon: Icons.logout,
                            title: "Logout",
                            subtitle: "Sign out from FitNova",
                            onTap: _logout,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    ));
  }
}

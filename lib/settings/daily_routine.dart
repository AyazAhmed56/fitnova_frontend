import '../theme/app_background.dart';
import '../theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fitnova/models/user_profile_model.dart';
import 'package:fitnova/services/supabase_service.dart';

class DailyRoutineScreen extends StatefulWidget {
  const DailyRoutineScreen({super.key});

  @override
  State<DailyRoutineScreen> createState() => _DailyRoutineScreenState();
}

class _DailyRoutineScreenState extends State<DailyRoutineScreen> {
  final SupabaseService _service = SupabaseService();

  UserProfileModel? profile;

  bool isLoading = true;
  bool isSaving = false;

  late TextEditingController wakeUpController;
  late TextEditingController officeController;
  late TextEditingController breakController;
  late TextEditingController workoutStartController;
  late TextEditingController workoutEndController;
  late TextEditingController exerciseController;
  late TextEditingController sleepController;
  late TextEditingController waterController;

  final Color primary = AppColors.primary;
  final Color lightGreen = AppColors.tint;

  @override
  void initState() {
    super.initState();

    wakeUpController = TextEditingController();
    officeController = TextEditingController();
    breakController = TextEditingController();
    workoutStartController = TextEditingController();
    workoutEndController = TextEditingController();
    exerciseController = TextEditingController();
    sleepController = TextEditingController();
    waterController = TextEditingController();

    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) {
      setState(() {
        isLoading = false;
      });
      return;
    }

    try {
      final result = await _service.getUserProfile(user.id);

      if (result != null) {
        profile = result;

        wakeUpController.text = result.wakeUp;
        officeController.text = result.officeTime;
        breakController.text = result.breakTime;
        _loadWorkoutTimeRange(result.workoutTime);
        exerciseController.text = result.exercise;
        sleepController.text = result.sleepHours;
        waterController.text = result.waterIntake;
      }
    } catch (e) {
      _showMessage("Failed to load routine: $e", Colors.red);
    }

    if (mounted) {
      setState(() {
        isLoading = false;
      });
    }
  }

  void _loadWorkoutTimeRange(String value) {
    // Existing records may contain a single time. Keep it as the start time
    // and leave the end time empty until the user selects one.
    final parts = value.split(RegExp(r'\s*(?:–|—| to | - )\s*'));
    if (parts.isNotEmpty) workoutStartController.text = parts.first.trim();
    if (parts.length > 1) workoutEndController.text = parts[1].trim();
  }

  Future<void> _selectTime(TextEditingController controller) async {
    final result = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );

    if (result != null && mounted) {
      setState(() => controller.text = result.format(context));
    }
  }

  Widget _workoutTimeRangeField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Expanded(
            child: _timePickerField(
              label: 'Workout From',
              controller: workoutStartController,
              icon: Icons.play_arrow_rounded,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _timePickerField(
              label: 'Workout To',
              controller: workoutEndController,
              icon: Icons.stop_rounded,
            ),
          ),
        ],
      ),
    );
  }

  Widget _timePickerField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
  }) {
    return TextFormField(
      controller: controller,
      readOnly: true,
      onTap: () => _selectTime(controller),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: primary),
        suffixIcon: const Icon(Icons.access_time),
        filled: true,
        fillColor: AppColors.card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Future<void> _saveRoutine() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    setState(() => isSaving = true);

    try {
      await _service.updateProfileFields(user.id, {
        'sleep_hours': sleepController.text.trim(),
        'water_intake': waterController.text.trim(),
        'workout_time': [
          workoutStartController.text.trim(),
          workoutEndController.text.trim(),
        ].where((time) => time.isNotEmpty).join(' - '),
        'break_time': breakController.text.trim(),
        'office_time': officeController.text.trim(),
        'exercise': exerciseController.text.trim(),
        'wake_up': wakeUpController.text.trim(),
      });

      if (!mounted) return;
      _showMessage('Daily routine updated successfully.', Colors.green);
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _showMessage('Failed to update routine: $e', Colors.red);
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  void _showMessage(String message, Color color) {
    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  Widget _timeField(
    String label,
    TextEditingController controller,
    IconData icon,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        readOnly: true,
        onTap: () => _selectTime(controller),
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: primary),
          suffixIcon: const Icon(Icons.access_time),
          filled: true,
          fillColor: AppColors.card,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _textField(
    String label,
    TextEditingController controller,
    IconData icon,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: primary),
          filled: true,
          fillColor: AppColors.card,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return AppBackground.main(child: Scaffold(
        body: Center(child: CircularProgressIndicator(color: primary)),
      ));
    }

    if (profile == null) {
      return const AppBackground.main(child: Scaffold(body: Center(child: Text("Profile not found"))));
    }

    return AppBackground.main(child: Scaffold(

      appBar: AppBar(
        title: const Text(
          "Daily Routine",
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
        elevation: 0,
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // HEADER
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),

                decoration: BoxDecoration(
                  color: lightGreen,
                  borderRadius: BorderRadius.circular(20),
                ),

                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: primary,
                      child: const Icon(Icons.schedule, color: Colors.white),
                    ),

                    const SizedBox(width: 14),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Daily Routine",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.ink,
                            ),
                          ),

                          const SizedBox(height: 4),

                          Text(
                            "Set your daily schedule for better planning.",
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              const Text(
                "Your Schedule",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 16),

              _timeField(
                "Wake Up Time",
                wakeUpController,
                Icons.wb_sunny_outlined,
              ),

              _timeField(
                "Office / Work Time",
                officeController,
                Icons.work_outline,
              ),

              _timeField(
                "Break Time",
                breakController,
                Icons.free_breakfast_outlined,
              ),

              _workoutTimeRangeField(),

              _textField(
                "Exercise Duration",
                exerciseController,
                Icons.timer_outlined,
              ),

              _textField(
                "Sleep Hours",
                sleepController,
                Icons.bedtime_outlined,
              ),

              _textField(
                "Daily Water Intake",
                waterController,
                Icons.water_drop_outlined,
              ),

              const SizedBox(height: 12),

              // SAVE BUTTON
              SizedBox(
                width: double.infinity,
                height: 54,

                child: ElevatedButton(
                  onPressed: isSaving ? null : _saveRoutine,

                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),

                  child: isSaving
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          "Save Changes",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    ));
  }

  @override
  void dispose() {
    wakeUpController.dispose();
    officeController.dispose();
    breakController.dispose();
    workoutStartController.dispose();
    workoutEndController.dispose();
    exerciseController.dispose();
    sleepController.dispose();
    waterController.dispose();

    super.dispose();
  }
}

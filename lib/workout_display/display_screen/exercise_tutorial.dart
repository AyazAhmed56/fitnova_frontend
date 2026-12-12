import '../../theme/app_background.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../theme/app_theme.dart';
import '../../widgets/app_nav_bar.dart';
import '../../widgets/design.dart';
import '../models/exercise_model.dart';

class ExerciseTutorialScreen extends StatelessWidget {
  final ExerciseModel exercise;

  const ExerciseTutorialScreen({super.key, required this.exercise});

  Future<void> _watch() => launchUrl(
    Uri.https('www.youtube.com', '/results', {
      'search_query': '${exercise.exerciseName} exercise tutorial',
    }),
    mode: LaunchMode.externalApplication,
  );

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: AppColors.tint,
      child: const Icon(
        Icons.fitness_center,
        size: 56,
        color: AppColors.primary,
      ),
    );
    final stats = [
      (exercise.sets, 'Sets'),
      if (exercise.reps.isNotEmpty)
        (exercise.reps, 'Reps')
      else
        (exercise.duration, 'Time'),
      (exercise.rest, 'Rest'),
      (exercise.difficulty, 'Level'),
    ].where((s) => s.$1.isNotEmpty).toList();
    final precautions = [
      ...exercise.precautions,
      'Stop if you feel sharp pain or dizziness.',
    ];

    return WorkoutBackground(child: Scaffold(
      appBar: const TopBar('Exercise tutorial'),
      bottomNavigationBar: const AppNavBar(),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(exercise.exerciseName, style: headingStyle),
          const SizedBox(height: 4),
          Text(
            [
              exercise.muscleGroup,
              exercise.equipmentRequired,
            ].where((e) => e.isNotEmpty).join(' · '),
            style: mutedStyle,
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  exercise.hasGif
                      ? Image.network(
                          exercise.gifUrl!,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => placeholder,
                        )
                      : placeholder,
                  Positioned(
                    left: 40,
                    right: 40,
                    bottom: 10,
                    child: ElevatedButton.icon(
                      onPressed: _watch,
                      icon: const Icon(Icons.play_arrow, size: 18),
                      label: const Text('Watch video tutorial'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 6, bottom: 10),
            child: Text('Video opens in YouTube', style: mutedStyle),
          ),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.tint,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                for (final s in stats)
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          s.$1,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        Text(s.$2, style: mutedStyle),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Text('How to do it', style: headingStyle.copyWith(fontSize: 17)),
          const SizedBox(height: 12),
          NumberedSteps(exercise.effectiveInstructions),
          if (exercise.commonMistakes.isNotEmpty) ...[
            Text(
              'Common mistakes to avoid',
              style: headingStyle.copyWith(fontSize: 15),
            ),
            const SizedBox(height: 8),
            for (final mistake in exercise.commonMistakes)
              Text('•  $mistake', style: const TextStyle(height: 1.6)),
            const SizedBox(height: 16),
          ],
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFBF0DC),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(precautions.join('\n'), style: mutedStyle),
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            'Back to workout',
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    ));
  }
}

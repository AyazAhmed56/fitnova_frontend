import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_background.dart';
import '../theme/app_theme.dart';

/// Runs [task] while the user plays "Rep Rush", a tap-to-rep challenge with
/// fitness tips. When the task finishes a pop-up says the plan is ready and a
/// Skip button appears. Pops with `true` on success, otherwise with the error.
Future<Object?> runWithGame(
  BuildContext context, {
  required Future<void> Function() task,
  required String kind,
}) {
  return Navigator.of(context).push<Object?>(
    PageRouteBuilder(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (_, _, _) => GeneratingScreen(task: task, kind: kind),
      transitionsBuilder: (_, a, _, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(
          scale: Tween(begin: 0.96, end: 1.0).animate(
            CurvedAnimation(parent: a, curve: Curves.easeOutCubic),
          ),
          child: child,
        ),
      ),
    ),
  );
}

class GeneratingScreen extends StatefulWidget {
  final Future<void> Function() task;

  /// "meal" or "workout".
  final String kind;

  const GeneratingScreen({super.key, required this.task, required this.kind});

  @override
  State<GeneratingScreen> createState() => _GeneratingScreenState();
}

class _GeneratingScreenState extends State<GeneratingScreen>
    with TickerProviderStateMixin {
  static const _tips = [
    'Protein at every meal keeps you full and helps muscles recover.',
    'Sleep 7–9 hours: most muscle repair happens while you rest.',
    'Drink a glass of water before each meal.',
    'Progressive overload: add a rep or a little weight each week.',
    'A 5-minute warm-up lowers your injury risk a lot.',
    'Consistency beats intensity. Show up, even on slow days.',
    'Walk 10 minutes after meals to steady blood sugar.',
    'Stretch after training while your muscles are warm.',
  ];

  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);
  late final _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );
  Timer? _tipTimer;
  Timer? _clock;
  int _reps = 0;
  int _best = 0;
  int _seconds = 0;
  int _tip = 0;
  bool _done = false;
  bool _dialogShown = false;
  Object? _error;

  String get _noun => widget.kind == 'meal' ? 'meal' : 'workout';

  String get _status {
    final steps = widget.kind == 'meal'
        ? [
            'Reading your profile…',
            'Balancing your macros…',
            'Picking meals you will love…',
            'Checking allergies…',
            'Writing your week…',
          ]
        : [
            'Reading your goals…',
            'Choosing the right exercises…',
            'Balancing muscle groups…',
            'Planning rest days…',
            'Writing your week…',
          ];
    return steps[(_seconds ~/ 5) % steps.length];
  }

  @override
  void initState() {
    super.initState();
    _tipTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (mounted) setState(() => _tip = (_tip + 1) % _tips.length);
    });
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _seconds++);
    });
    _run();
  }

  Future<void> _run() async {
    try {
      await widget.task();
    } catch (e) {
      _error = e;
    }
    if (!mounted) return;
    _tipTimer?.cancel();
    _clock?.cancel();
    if (_error != null) {
      Navigator.of(context).pop(_error);
      return;
    }
    setState(() => _done = true);
    _showReady();
  }

  Future<void> _showReady() async {
    if (_dialogShown) return;
    _dialogShown = true;
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 420),
      transitionBuilder: (_, a, _, child) => ScaleTransition(
        scale: CurvedAnimation(parent: a, curve: Curves.elasticOut),
        child: FadeTransition(opacity: a, child: child),
      ),
      pageBuilder: (ctx, _, _) => Center(
        child: Material(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(28),
          child: Padding(
            padding: const EdgeInsets.all(26),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [AppColors.primary, AppColors.accent],
                      ),
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      size: 46,
                      color: AppColors.onPrimary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Your $_noun plan is ready!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    switch (widget.kind) {
                      'meal' =>
                        'Your personalised meal plan has been generated in the Diet section.',
                      'workout' =>
                        'Your personalised workout plan has been generated in the Workout section.',
                      _ =>
                        'Your meal and workout plans have been generated in the Diet and Workout sections.',
                    },
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: Text('View my $_noun plan'),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  void _rep() {
    setState(() {
      _reps++;
      if (_reps > _best) _best = _reps;
    });
    _pop.forward(from: 0);
  }

  String get _rank {
    if (_reps >= 100) return 'Beast mode';
    if (_reps >= 60) return 'Athlete';
    if (_reps >= 30) return 'Getting strong';
    if (_reps >= 10) return 'Warmed up';
    return 'Tap to start';
  }

  @override
  void dispose() {
    _pulse.dispose();
    _pop.dispose();
    _tipTimer?.cancel();
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _done,
      child: AppBackground.diet(
        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'CREATING YOUR ${_noun.toUpperCase()} PLAN',
                              style: TextStyle(
                                fontSize: 11,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w800,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 300),
                            child: _done
                                ? TextButton.icon(
                                    key: const ValueKey('skip'),
                                    onPressed: () =>
                                        Navigator.of(context).pop(true),
                                    icon: const Icon(Icons.close, size: 18),
                                    label: const Text('Skip'),
                                  )
                                : const SizedBox(key: ValueKey('none')),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 350),
                        child: Text(
                          _status,
                          key: ValueKey(_status),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'This takes a minute. Play Rep Rush while you wait!',
                        style: TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          minHeight: 6,
                          color: AppColors.primary,
                          backgroundColor: AppColors.border,
                        ),
                      ),
                      Expanded(child: Center(child: _game())),
                      _tipCard(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _game() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$_reps',
          style: TextStyle(
            fontSize: 56,
            height: 1,
            fontWeight: FontWeight.w900,
            color: AppColors.primary,
          ),
        ),
        Text(
          'REPS · $_rank',
          style: TextStyle(
            fontSize: 12,
            letterSpacing: 1,
            fontWeight: FontWeight.w700,
            color: AppColors.muted,
          ),
        ),
        const SizedBox(height: 22),
        GestureDetector(
          onTapDown: (_) => _rep(),
          child: AnimatedBuilder(
            animation: Listenable.merge([_pulse, _pop]),
            builder: (context, _) {
              final breathe = 1 + 0.05 * math.sin(_pulse.value * math.pi);
              final squash = 1 - 0.1 * math.sin(_pop.value * math.pi);
              return Transform.scale(
                scale: breathe * squash,
                child: Container(
                  width: 190,
                  height: 190,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.primary, AppColors.accent],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.45),
                        blurRadius: 30 + 14 * _pulse.value,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.fitness_center_rounded,
                    size: 78,
                    color: AppColors.onPrimary,
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _best == 0 ? 'Tap the dumbbell to lift!' : 'Best this session: $_best',
          style: TextStyle(fontSize: 12, color: AppColors.muted),
        ),
      ],
    );
  }

  Widget _tipCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(Icons.lightbulb_rounded, color: AppColors.accent),
          const SizedBox(width: 12),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              child: Text(
                _tips[_tip],
                key: ValueKey(_tip),
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: AppColors.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

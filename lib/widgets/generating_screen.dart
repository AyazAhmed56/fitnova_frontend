import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_background.dart';
import '../theme/app_theme.dart';

/// Runs [task] while the user plays "Myth or Fact" or follows a breathing
/// guide, with fitness tips. When the task finishes a pop-up says the plan is ready and a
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
          scale: Tween(
            begin: 0.96,
            end: 1.0,
          ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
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
  Timer? _tipTimer;
  Timer? _clock;
  int _seconds = 0;
  int _mode = 0;
  int _q = 0;
  int _score = 0;
  bool? _answer;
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

  @override
  void dispose() {
    _pulse.dispose();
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
                        'This takes about a minute. Try a quick game while you wait!',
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
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: 0,
              icon: Icon(Icons.quiz_outlined, size: 18),
              label: Text('Myth or Fact'),
            ),
            ButtonSegment(
              value: 1,
              icon: Icon(Icons.self_improvement, size: 18),
              label: Text('Breathe'),
            ),
          ],
          selected: {_mode},
          onSelectionChanged: (v) => setState(() => _mode = v.first),
        ),
        const SizedBox(height: 18),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          child: _mode == 0
              ? _quiz()
              : _Breathe(key: const ValueKey('b'), pulse: _pulse),
        ),
      ],
    );
  }

  static const _quizData = [
    (
      'Lifting weights makes women bulky.',
      false,
      'Building big muscle takes years of heavy training and a calorie surplus.',
    ),
    (
      'Muscle burns more calories at rest than fat does.',
      true,
      'More muscle raises your resting energy use a little.',
    ),
    (
      'You can turn fat on one body part into muscle.',
      false,
      'Fat and muscle are different tissues. You cannot spot-reduce fat.',
    ),
    (
      'Protein after a workout helps muscle repair.',
      true,
      'Aim for protein within a few hours of training.',
    ),
    (
      'Sweating more means you burn more fat.',
      false,
      'Sweat only cools you down. It is not a measure of fat loss.',
    ),
    (
      'Sleep affects how well you recover from training.',
      true,
      'Most muscle repair and hormone balance happens in deep sleep.',
    ),
    (
      'Carbs are always bad for weight loss.',
      false,
      'Carbs fuel training. Portion and quality matter most.',
    ),
    (
      'Stretching after a workout can help reduce stiffness.',
      true,
      'Gentle stretching while warm helps you feel looser.',
    ),
    (
      'You must train every day to see results.',
      false,
      'Rest days are when your body adapts and gets stronger.',
    ),
    (
      'Drinking water supports performance and recovery.',
      true,
      'Even mild dehydration lowers strength and focus.',
    ),
  ];

  Widget _quiz() {
    if (_q >= _quizData.length) {
      return Column(
        key: const ValueKey('done'),
        children: [
          Icon(Icons.emoji_events_rounded, size: 64, color: AppColors.accent),
          const SizedBox(height: 10),
          Text(
            'Score: $_score / ${_quizData.length}',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.primaryDark,
            ),
          ),
          TextButton(
            onPressed: () => setState(() {
              _q = 0;
              _score = 0;
              _answer = null;
            }),
            child: const Text('Play again'),
          ),
        ],
      );
    }
    final (text, isFact, why) = _quizData[_q];
    final answered = _answer != null;
    final correct = answered && _answer == isFact;
    return Column(
      key: ValueKey('q$_q'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Question ${_q + 1} of ${_quizData.length}  ·  Score $_score',
          style: TextStyle(fontSize: 11, color: AppColors.muted),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: AppColors.hero),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              height: 1.35,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (!answered)
          Row(
            children: [
              for (final fact in [false, true])
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(left: fact ? 8 : 0),
                    child: OutlinedButton.icon(
                      onPressed: () => setState(() {
                        _answer = fact;
                        if (fact == isFact) _score++;
                      }),
                      icon: Icon(fact ? Icons.check_rounded : Icons.close),
                      label: Text(fact ? 'Fact' : 'Myth'),
                    ),
                  ),
                ),
            ],
          )
        else ...[
          Text(
            correct ? 'Correct!' : 'Not quite.',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: correct ? AppColors.primary : Colors.redAccent,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${isFact ? 'Fact' : 'Myth'}: $why',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, height: 1.4, color: AppColors.ink),
          ),
          TextButton(
            onPressed: () => setState(() {
              _q++;
              _answer = null;
            }),
            child: Text(_q == _quizData.length - 1 ? 'See score' : 'Next'),
          ),
        ],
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

/// A guided breathing circle: in for 4s, hold 4s, out for 6s.
class _Breathe extends StatefulWidget {
  final Animation<double> pulse;
  const _Breathe({super.key, required this.pulse});

  @override
  State<_Breathe> createState() => _BreatheState();
}

class _BreatheState extends State<_Breathe>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value * 14;
        double size;
        String label;
        if (t < 4) {
          size = Curves.easeInOut.transform(t / 4);
          label = 'Breathe in';
        } else if (t < 8) {
          size = 1;
          label = 'Hold';
        } else {
          size = 1 - Curves.easeInOut.transform((t - 8) / 6);
          label = 'Breathe out';
        }
        final d = 120 + 80 * size;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 210,
              child: Center(
                child: Container(
                  width: d,
                  height: d,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [AppColors.primary, AppColors.accent],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.4),
                        blurRadius: 20 + 30 * size,
                      ),
                    ],
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: AppColors.onPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
            Text(
              'Relax your shoulders and follow the circle.',
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        );
      },
    );
  }
}

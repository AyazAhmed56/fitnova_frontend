import 'package:flutter/material.dart';

import '../theme/app_background.dart';
import '../theme/app_theme.dart';
import 'design.dart';

/// One slide of a [QuestionFlow].
class QStep {
  final String title;
  final String? hint;
  final Widget Function(BuildContext context, VoidCallback next) builder;

  /// Moves on by itself after the answer is tapped (single-choice slides).
  final bool auto;

  /// Whether Continue is enabled.
  final bool valid;

  const QStep({
    required this.title,
    required this.builder,
    this.hint,
    this.auto = false,
    this.valid = true,
  });

  /// A single-choice slide: tapping saves the answer and slides to the next.
  factory QStep.single({
    required String title,
    String? hint,
    required List<String> options,
    required String value,
    required ValueChanged<String> onPick,
    int columns = 2,
  }) {
    return QStep(
      title: title,
      hint: hint,
      auto: true,
      builder: (context, next) => ChoiceGrid(
        options: options,
        columns: columns,
        big: true,
        selected: {value},
        onTap: (v) {
          onPick(v);
          next();
        },
      ),
    );
  }

  /// A multi-choice slide with a Continue button.
  factory QStep.multi({
    required String title,
    String? hint,
    required List<String> options,
    required Set<String> values,
    required ValueChanged<String> onToggle,
    int columns = 2,
    VoidCallback? onAll,
    VoidCallback? onNone,
  }) {
    final grid = ChoiceGrid(
      options: options,
      columns: columns,
      big: true,
      selected: values,
      onTap: onToggle,
    );
    return QStep(
      title: title,
      hint: hint,
      builder: (context, next) => onAll == null && onNone == null
          ? grid
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (onAll != null)
                      TextButton.icon(
                        onPressed: onAll,
                        icon: const Icon(Icons.done_all_rounded, size: 18),
                        label: const Text('Select all'),
                      ),
                    if (onNone != null)
                      TextButton.icon(
                        onPressed: onNone,
                        icon: const Icon(Icons.layers_clear_outlined, size: 18),
                        label: const Text('None'),
                      ),
                  ],
                ),
                grid,
              ],
            ),
    );
  }
}

/// Full-screen questionnaire: one or two questions per slide, answers are
/// saved as they are tapped, and slides glide sideways. Nothing scrolls; a
/// slide that is too tall for a small screen is scaled to fit.
class QuestionFlow extends StatefulWidget {
  final String label;
  final String finishLabel;
  final List<QStep> steps;
  final VoidCallback onFinish;
  final bool workout;
  final bool busy;

  const QuestionFlow({
    super.key,
    required this.label,
    required this.steps,
    required this.onFinish,
    this.finishLabel = 'Finish',
    this.workout = false,
    this.busy = false,
  });

  @override
  State<QuestionFlow> createState() => _QuestionFlowState();
}

class _QuestionFlowState extends State<QuestionFlow> {
  final _controller = PageController();
  int _page = 0;
  bool _moving = false;

  bool get _last => _page == widget.steps.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _go(int page) async {
    if (_moving || page < 0 || page >= widget.steps.length) return;
    _moving = true;
    FocusManager.instance.primaryFocus?.unfocus();
    await _controller.animateToPage(
      page,
      duration: const Duration(milliseconds: 460),
      curve: Curves.easeInOutCubicEmphasized,
    );
    _moving = false;
  }

  Future<void> _next() async {
    if (_last) {
      widget.onFinish();
      return;
    }
    // A short beat so the tapped answer is seen before the slide moves.
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (mounted) _go(_page + 1);
  }

  @override
  Widget build(BuildContext context) {
    final steps = widget.steps;
    final scaffold = PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(_page - 1);
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  _header(steps.length),
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: steps.length,
                      onPageChanged: (p) => setState(() => _page = p),
                      itemBuilder: (context, i) => _slide(context, i),
                    ),
                  ),
                  _footer(steps[_page]),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return widget.workout
        ? WorkoutBackground(child: scaffold)
        : AppBackground.diet(child: scaffold);
  }

  Widget _header(int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 20, 0),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: widget.busy
                    ? null
                    : _page == 0
                    ? () => Navigator.maybePop(context)
                    : () => _go(_page - 1),
              ),
              Expanded(
                child: Text(
                  widget.label.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w800,
                    color: AppColors.muted,
                  ),
                ),
              ),
              Text(
                '${_page + 1} / $count',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 12, top: 4),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: (_page + 1) / count),
                duration: const Duration(milliseconds: 460),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => LinearProgressIndicator(
                  value: v,
                  minHeight: 6,
                  color: AppColors.primary,
                  backgroundColor: AppColors.border,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _slide(BuildContext context, int i) {
    final step = widget.steps[i];
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        var delta = 0.0;
        if (_controller.hasClients && _controller.position.haveDimensions) {
          delta = ((_controller.page ?? _page.toDouble()) - i).clamp(-1.0, 1.0);
        } else {
          delta = (_page - i).toDouble();
        }
        return Opacity(
          opacity: (1 - delta.abs() * 1.1).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(-delta * 40, 0),
            child: Transform.scale(scale: 1 - delta.abs() * 0.06, child: child),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
        child: Align(
          alignment: const Alignment(0, -0.25),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: (MediaQuery.sizeOf(context).width.clamp(0, 560) - 48)
                  .toDouble(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(step.title, style: headingStyle),
                  if (step.hint != null) ...[
                    const SizedBox(height: 8),
                    Text(step.hint!, style: mutedStyle.copyWith(fontSize: 13)),
                  ],
                  const SizedBox(height: 22),
                  step.builder(context, _next),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _footer(QStep step) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 18),
      child: PrimaryButton(
        _last ? widget.finishLabel : 'Continue',
        busy: widget.busy,
        onPressed: step.valid ? _next : () {},
      ),
    );
  }
}

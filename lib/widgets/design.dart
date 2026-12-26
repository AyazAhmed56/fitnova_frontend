import '../theme/app_background.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_nav_bar.dart';

/// Back arrow with a small spaced label, used at the top of the new screens.
class TopBar extends StatelessWidget implements PreferredSizeWidget {
  final String label;
  final VoidCallback? onBack;

  const TopBar(this.label, {super.key, this.onBack});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      titleSpacing: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: onBack ?? () => Navigator.maybePop(context),
      ),
      title: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          letterSpacing: 1,
          fontWeight: FontWeight.w700,
          // White on the workout header photo, grey elsewhere.
          color:
              Theme.of(context).appBarTheme.foregroundColor == Colors.white
              ? Colors.white
              : AppColors.muted,
        ),
      ),
    );
  }
}

/// One page of a two-step questionnaire.
class SetupPage extends StatelessWidget {
  final String label;
  final int step;
  final String title;
  final String subtitle;
  final List<Widget> children;
  final String buttonText;
  final String footnote;
  final bool busy;
  final VoidCallback onNext;
  final VoidCallback? onBack;
  final bool workout;

  const SetupPage({
    super.key,
    required this.label,
    required this.step,
    required this.title,
    required this.subtitle,
    required this.children,
    required this.buttonText,
    required this.footnote,
    required this.onNext,
    this.busy = false,
    this.onBack,
    this.workout = false,
  });

  @override
  Widget build(BuildContext context) {
    final page = Scaffold(
      appBar: TopBar(label, onBack: onBack),
      bottomNavigationBar: const AppNavBar(),
      body: ListView(
        key: ValueKey(step),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Row(
            children: [
              for (var i = 1; i <= 2; i++)
                Expanded(
                  child: Container(
                    height: 4,
                    margin: EdgeInsets.only(right: i == 1 ? 8 : 0),
                    decoration: BoxDecoration(
                      color: i <= step ? AppColors.primary : AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),
          Text(title, style: headingStyle),
          const SizedBox(height: 8),
          Text(subtitle, style: mutedStyle),
          ...children,
          const SizedBox(height: 24),
          Center(child: Text('$step / 2', style: mutedStyle)),
          const SizedBox(height: 12),
          PrimaryButton(buttonText, busy: busy, onPressed: onNext),
          const SizedBox(height: 10),
          Center(
            child: Text(
              busy ? 'Creating your plan. This can take a minute.' : footnote,
              style: mutedStyle,
            ),
          ),
        ],
      ),
    );

    return workout
        ? WorkoutBackground(child: page)
        : AppBackground.diet(child: page);
  }
}

TextStyle get headingStyle => TextStyle(
  fontSize: 27,
  height: 1.15,
  fontWeight: FontWeight.w800,
  color: AppColors.primaryDark,
);

TextStyle get mutedStyle => TextStyle(
  fontSize: 12,
  height: 1.45,
  color: AppColors.muted,
);

class Question extends StatelessWidget {
  final String text;
  final String? hint;

  const Question(this.text, {super.key, this.hint});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          if (hint != null) Text(hint!, style: mutedStyle),
        ],
      ),
    );
  }
}

/// Outlined options laid out in equal columns; selected ones are filled.
class ChoiceGrid extends StatelessWidget {
  final List<String> options;
  final Set<String> selected;
  final ValueChanged<String> onTap;
  final int columns;
  final bool big;

  const ChoiceGrid({
    super.key,
    required this.options,
    required this.selected,
    required this.onTap,
    this.columns = 2,
    this.big = false,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final width = (box.maxWidth - 8 * (columns - 1)) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in options)
              SizedBox(
                width: width.floorToDouble(),
                child: Material(
                  color: selected.contains(option)
                      ? AppColors.primary
                      : AppColors.card,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(color: AppColors.border),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => onTap(option),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: big ? 18 : 11,
                        horizontal: 6,
                      ),
                      child: Text(
                        option,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: big ? 14 : 12,
                          fontWeight: FontWeight.w600,
                          color: selected.contains(option)
                              ? AppColors.onPrimary
                              : AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// White text box with an optional unit on the right.
class SetupField extends StatelessWidget {
  final TextEditingController controller;
  final String? suffix;
  final String? hint;
  final int lines;

  const SetupField(
    this.controller, {
    super.key,
    this.suffix,
    this.hint,
    this.lines = 1,
  });

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color),
    );

    return TextField(
      controller: controller,
      maxLines: lines,
      style: TextStyle(fontSize: 14, color: AppColors.ink),
      decoration: InputDecoration(
        hintText: hint,
        suffixText: suffix,
        fillColor: AppColors.card,
        border: border(AppColors.border),
        enabledBorder: border(AppColors.border),
        focusedBorder: border(AppColors.primary),
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  final String text;
  final bool busy;
  final VoidCallback onPressed;

  const PrimaryButton(
    this.text, {
    super.key,
    required this.onPressed,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: busy ? null : onPressed,
        style: ElevatedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: busy
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }
}

/// Numbered instructions, as on the recipe and tutorial screens.
class NumberedSteps extends StatelessWidget {
  final List<String> steps;

  const NumberedSteps(this.steps, {super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 11,
                  backgroundColor: AppColors.primary,
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(fontSize: 11, color: AppColors.onPrimary),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    steps[i],
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

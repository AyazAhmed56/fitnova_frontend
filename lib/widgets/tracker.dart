import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';
import 'design.dart';

/// White card with the soft shadow used on the home, diet and workout screens.
class SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final VoidCallback? onTap;

  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.border.withValues(alpha: AppColors.isDark ? 0.9 : 0.6),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.glow.withValues(
              alpha: AppColors.isDark ? 0.25 : 0.4,
            ),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: color ?? AppColors.card,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Circular progress with a label in the middle.
class ProgressRing extends StatelessWidget {
  final double value;
  final String label;
  final double size;

  const ProgressRing({
    super.key,
    required this.value,
    required this.label,
    this.size = 76,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.card,
        shape: BoxShape.circle,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.square(
            dimension: size - 14,
            child: CircularProgressIndicator(
              value: value.clamp(0, 1),
              strokeWidth: 6,
              color: AppColors.primary,
              backgroundColor: AppColors.tint,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.2,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// The current week with today highlighted, and a ring on the right.
class WeekCard extends StatelessWidget {
  final Widget? ring;

  const WeekCard({super.key, this.ring});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.tint,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            DateFormat('MMMM yyyy').format(now),
            style: headingStyle.copyWith(fontSize: 14),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              // Sunday first, as in the design.
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: _day(
                    DateTime(now.year, now.month, now.day - now.weekday % 7 + i),
                    now,
                  ),
                ),
              if (ring != null) ...[const SizedBox(width: 8), ring!],
            ],
          ),
        ],
      ),
    );
  }

  Widget _day(DateTime date, DateTime now) {
    final today = DateUtils.isSameDay(date, now);
    final color = today ? AppColors.onPrimary : AppColors.ink;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 1),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: today ? AppColors.primary : null,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text(
            DateFormat('E').format(date).substring(0, 1),
            style: TextStyle(fontSize: 11, color: color),
          ),
          const SizedBox(height: 6),
          FittedBox(
            child: Text(
              '${date.day}',
              style: TextStyle(fontWeight: FontWeight.w700, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small card whose background fills up with progress.
class FillStat extends StatelessWidget {
  final String label;
  final String value;
  final double progress;

  const FillStat(this.label, this.value, {super.key, this.progress = 0});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: SoftCard(
        padding: EdgeInsets.zero,
        child: SizedBox(
          height: 66,
          child: Stack(
            children: [
              Positioned.fill(
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: progress.clamp(0, 1),
                  child: ColoredBox(color: AppColors.tint),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    FittedBox(child: Text(value, style: mutedStyle)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Network photo with an icon when there is none.
class Photo extends StatelessWidget {
  final String? url;
  final IconData icon;

  const Photo(this.url, {super.key, this.icon = Icons.restaurant});

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: AppColors.tint,
      child: Center(child: Icon(icon, color: AppColors.primary, size: 30)),
    );
    final link = url ?? '';
    if (link.isEmpty) return placeholder;

    return Image.network(
      link,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}

/// Picture on the left, details in the middle, tick on the right.
class ListPhotoCard extends StatelessWidget {
  final String? image;
  final IconData icon;
  final String title;
  final String subtitle;
  final String footer;
  final bool done;
  final VoidCallback onToggle;
  final VoidCallback onTap;

  const ListPhotoCard({
    super.key,
    required this.image,
    required this.title,
    required this.subtitle,
    required this.footer,
    required this.done,
    required this.onToggle,
    required this.onTap,
    this.icon = Icons.restaurant,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: SizedBox(
          height: 88,
          child: Row(
            children: [
              SizedBox(width: 92, height: 88, child: Photo(image, icon: icon)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: mutedStyle,
                    ),
                    Text(footer, maxLines: 1, style: mutedStyle),
                  ],
                ),
              ),
              IconButton(
                tooltip: done ? 'Mark as not done' : 'Mark as done',
                icon: Icon(
                  done ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: AppColors.primary,
                ),
                onPressed: onToggle,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A row that opens another screen.
class LinkTile extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  const LinkTile(this.icon, this.text, this.onTap, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SoftCard(
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, color: AppColors.primary),
            const SizedBox(width: 14),
            Expanded(child: Text(text)),
            Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

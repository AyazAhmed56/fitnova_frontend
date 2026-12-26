import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class SelectionChip extends StatelessWidget {
  final String title;
  final bool selected;
  final VoidCallback onTap;

  const SelectionChip({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(title, style: TextStyle(color: AppColors.ink)),
      selected: selected,
      selectedColor: AppColors.tint,
      checkmarkColor: AppColors.primary,

      side: BorderSide(
        color: selected ? AppColors.primary : AppColors.border,
      ),

      onSelected: (_) => onTap(),
    );
  }
}

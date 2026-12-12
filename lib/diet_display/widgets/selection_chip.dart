import 'package:flutter/material.dart';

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
      label: Text(title),
      selected: selected,
      selectedColor: Colors.green.shade100,
      checkmarkColor: const Color(0xFF245B47),

      side: BorderSide(
        color: selected ? const Color(0xFF245B47) : Colors.grey.shade300,
      ),

      onSelected: (_) => onTap(),
    );
  }
}

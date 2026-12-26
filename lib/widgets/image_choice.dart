import 'package:flutter/material.dart';

import '../diet_display/widgets/selection_card.dart';
import '../models/selection_item.dart';

/// Picture cards in two columns, for use inside a [QStep]. Sized from the
/// available width so nothing needs to scroll.
class ImageChoice extends StatelessWidget {
  final List<SelectionItem> items;
  final String value;
  final ValueChanged<String> onPick;

  const ImageChoice({
    super.key,
    required this.items,
    required this.value,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = (box.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final item in items)
              SizedBox(
                width: w.floorToDouble(),
                height: w * 0.78,
                child: SelectionCard(
                  title: item.title,
                  image: item.image,
                  selected: value == item.title,
                  onTap: () => onPick(item.title),
                ),
              ),
          ],
        );
      },
    );
  }
}

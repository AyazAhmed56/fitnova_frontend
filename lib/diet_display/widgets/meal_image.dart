import 'package:flutter/material.dart';

/// Round dish photo that shows [fallback] when there is no usable image.
class MealImage extends StatelessWidget {
  final String? url;
  final double size;
  final Widget fallback;

  const MealImage({
    super.key,
    required this.url,
    required this.size,
    required this.fallback,
  });

  @override
  Widget build(BuildContext context) {
    final link = url;
    if (link == null || link.isEmpty) return fallback;

    return ClipOval(
      child: Image.network(
        link,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

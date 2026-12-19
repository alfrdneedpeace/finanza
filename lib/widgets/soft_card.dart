import 'package:flutter/material.dart';
import '../models/categories.dart';

Color cardColorOf(BuildContext c) => Theme.of(c).brightness == Brightness.dark
    ? const Color(0xFF131C31)
    : const Color(0xFFF3F5F8);

Color mutedOf(BuildContext c) =>
    Theme.of(c).colorScheme.onSurface.withAlpha(150);

class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.color,
    this.padding = const EdgeInsets.all(16),
  });
  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: color ?? cardColorOf(context),
          borderRadius: BorderRadius.circular(20),
        ),
        child: child,
      );
}

/// Lingkaran berisi ikon kategori.
class IconDot extends StatelessWidget {
  const IconDot({super.key, required this.cat, this.size = 40});
  final Cat cat;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: cat.color.withAlpha(36),
        ),
        child: Icon(cat.icon, color: cat.color, size: size * 0.5),
      );
}

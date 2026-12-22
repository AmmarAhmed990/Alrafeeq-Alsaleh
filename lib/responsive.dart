import 'package:flutter/material.dart';

/// شاشة عريضة (كمبيوتر أو تابلت): شريط علوي وشبكة أعمدة.
bool isWide(BuildContext c) => MediaQuery.sizeOf(c).width > 800;

const double kContentMax = 1100;

/// ظل ناعم منتشر بدل الحدود الثقيلة.
List<BoxShadow> softShadow({bool hover = false}) => [
      BoxShadow(
        color: Colors.black.withOpacity(hover ? 0.07 : 0.05),
        blurRadius: hover ? 8 : 2,
        offset: Offset(0, hover ? 2 : 1),
      ),
    ];

/// خط رفيع حول البطاقات بلون النص نفسه.
Border hairline(BuildContext c) => Border.all(color: Theme.of(c).colorScheme.onSurface.withOpacity(0.08));

Color cardColor(BuildContext c) {
  final t = Theme.of(c);
  return t.brightness == Brightness.light ? const Color(0xFFFFFCF5) : t.colorScheme.surfaceContainerLow;
}

/// زاوية البطاقات الناعمة.
const double kRadius = 16;

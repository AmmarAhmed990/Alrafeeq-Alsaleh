import 'package:flutter/material.dart';

/// شاشة عريضة (كمبيوتر أو تابلت): شريط علوي وشبكة أعمدة.
bool isWide(BuildContext c) => MediaQuery.sizeOf(c).width > 800;

const double kContentMax = 1100;

/// ظل ناعم منتشر بدل الحدود الثقيلة.
List<BoxShadow> softShadow({bool hover = false}) => [
      BoxShadow(
        color: Color(0xFF5A4A2A).withOpacity(hover ? 0.08 : 0.045),
        blurRadius: hover ? 32 : 24,
        offset: Offset(0, hover ? 12 : 8),
      ),
    ];

Color cardColor(BuildContext c) {
  final t = Theme.of(c);
  return t.brightness == Brightness.light ? const Color(0xFFFFFCF5) : t.colorScheme.surfaceContainerLow;
}

/// زاوية البطاقات الناعمة.
const double kRadius = 22;

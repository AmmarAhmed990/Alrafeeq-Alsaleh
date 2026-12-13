import 'package:flutter/material.dart';

/// وميض (Shimmer) بدل مؤشر التحميل الدائري: مكان المحتوى يظهر رمادياً ويمرّ عليه ضوء خفيف،
/// فيبدو التحميل أسرع وأهدأ.
class Shimmer extends StatefulWidget {
  final Widget child;
  const Shimmer({super.key, required this.child});

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark ? const Color(0xFF2E2C29) : const Color(0xFFE9E3D6);
    final hi = dark ? const Color(0xFF3D3A36) : const Color(0xFFF7F3EA);
    return AnimatedBuilder(
      animation: c,
      builder: (_, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (r) {
          final x = -1.5 + 3 * c.value;
          return LinearGradient(
            begin: Alignment(x - 1, 0),
            end: Alignment(x + 1, 0),
            colors: [base, hi, base],
            stops: const [0.3, 0.5, 0.7],
          ).createShader(r);
        },
        child: child,
      ),
      child: widget.child,
    );
  }
}

/// كتلة رمادية بزوايا دائرية (تُستخدم داخل Shimmer).
class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  const SkeletonBox({super.key, this.width, this.height = 14, this.radius = 8});

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(radius)),
      );
}

/// أسطر نص وهمية بأطوال مختلفة، مثل فقرة تفسير أو صفحة مصحف.
class SkeletonLines extends StatelessWidget {
  final int lines;
  final double height, gap;
  const SkeletonLines({super.key, this.lines = 4, this.height = 14, this.gap = 12});

  @override
  Widget build(BuildContext context) {
    const widths = [1.0, 0.92, 0.97, 0.85, 0.95, 0.7];
    return Shimmer(
      child: LayoutBuilder(
        builder: (_, cons) => Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < lines; i++) ...[
            if (i > 0) SizedBox(height: gap),
            SkeletonBox(
              width: cons.maxWidth * (i == lines - 1 ? 0.55 : widths[i % widths.length]),
              height: height,
            ),
          ],
        ]),
      ),
    );
  }
}

/// بطاقات وهمية (مثل قائمة أعضاء المجموعة).
class SkeletonCards extends StatelessWidget {
  final int count;
  const SkeletonCards({super.key, this.count = 3});

  @override
  Widget build(BuildContext context) => Shimmer(
        child: Column(children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            const SkeletonBox(height: 96, radius: 22),
          ],
        ]),
      );
}

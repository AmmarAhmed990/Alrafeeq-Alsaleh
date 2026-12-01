import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'data.dart';
import 'responsive.dart';

/// صفحة بعرض أقصى مريح. في الشاشات العريضة تُوزَّع البطاقات على عمودين
/// (أول [span] عناصر تبقى بعرض كامل فوق الأعمدة).
class PageColumn extends StatelessWidget {
  final List<Widget> children;
  final double maxWidth;
  final bool twoColumn;
  final int span;
  final List<Widget> footer;
  const PageColumn({
    super.key,
    required this.children,
    this.footer = const [],
    this.maxWidth = 760,
    this.twoColumn = false,
    this.span = 0,
  });

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final pad = wide ? 32.0 : 16.0;
    final gap = wide ? 24.0 : 20.0;

    Widget body;
    if (wide && twoColumn) {
      final top = children.take(span).toList();
      final rest = children.skip(span).toList();
      final left = <Widget>[], right = <Widget>[];
      for (var i = 0; i < rest.length; i++) {
        (i.isEven ? left : right).add(rest[i]);
      }
      Widget col(List<Widget> l) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < l.length; i++) ...[
                if (i > 0) SizedBox(height: gap),
                l[i],
              ],
            ],
          );
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final t in top) ...[t, SizedBox(height: gap)],
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: col(left)),
          SizedBox(width: gap),
          Expanded(child: col(right)),
        ]),
        for (final f in footer) ...[SizedBox(height: gap), f],
      ]);
    } else {
      final all = [...children, ...footer];
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < all.length; i++) ...[
          if (i > 0) SizedBox(height: gap),
          all[i],
        ],
      ]);
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(pad),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: (twoColumn && wide) ? kContentMax : maxWidth),
            child: body,
          ),
        ),
      ),
    );
  }
}

class BannerBox extends StatelessWidget {
  final String text;
  const BannerBox(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.tertiaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(children: [
        Icon(Icons.notifications_active_outlined, color: cs.onTertiaryContainer),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: cs.onTertiaryContainer, fontWeight: FontWeight.w600),
          ),
        ),
      ]),
    );
  }
}

/// بطاقة بيضاء بزوايا دائرية وظل ناعم، وتتحرك قليلاً عند مرور الفأرة.
class Panel extends StatefulWidget {
  final Widget child;
  const Panel({super.key, required this.child});

  @override
  State<Panel> createState() => _PanelState();
}

class _PanelState extends State<Panel> {
  bool hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, hover ? -2 : 0, 0),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: cardColor(context),
          borderRadius: BorderRadius.circular(isWide(context) ? 16 : 20),
          boxShadow: softShadow(hover: hover),
        ),
        child: widget.child,
      ),
    );
  }
}

/// بطاقة ناعمة بدون حشوة (للقوائم).
class SoftCard extends StatelessWidget {
  final Widget child;
  const SoftCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor(context),
        borderRadius: BorderRadius.circular(isWide(context) ? 16 : 20),
        boxShadow: softShadow(),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

/// شعار التطبيق المربع بزوايا دائرية.
class Brand extends StatelessWidget {
  final double size;
  const Brand({super.key, this.size = 56});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'شعار الرفيق الصالح',
      image: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.26),
        child: Image.asset('assets/icon/brand.png', width: size, height: size, fit: BoxFit.cover),
      ),
    );
  }
}

/// العبارة التحفيزية.
class MottoCard extends StatelessWidget {
  const MottoCard({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (!isWide(context)) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: cs.secondaryContainer,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Flexible(
            child: Text(
              motto,
              textAlign: TextAlign.center,
              style: GoogleFonts.amiri(
                fontSize: 18,
                height: 1.6,
                fontWeight: FontWeight.bold,
                color: cs.onSecondaryContainer,
              ),
            ),
          ),
        ]),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      decoration: BoxDecoration(
        color: cs.secondaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(children: [
        Text(
          motto,
          textAlign: TextAlign.center,
          style: GoogleFonts.amiri(
            fontSize: 22,
            height: 1.7,
            fontWeight: FontWeight.bold,
            color: cs.onSecondaryContainer,
          ),
        ),
      ]),
    );
  }
}

/// نقاط آخر سبعة أيام: on / miss / now / na
class DotsRow extends StatelessWidget {
  final List<String> states;
  const DotsRow(this.states, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final s in states)
          Container(
            width: 9,
            height: 9,
            margin: const EdgeInsets.only(left: 4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: s == 'on' ? cs.primary : Colors.transparent,
              border: Border.all(
                width: 1.5,
                color: s == 'on'
                    ? cs.primary
                    : s == 'now'
                        ? cs.primary
                        : s == 'miss'
                            ? cs.outline
                            : cs.outlineVariant,
              ),
            ),
          ),
      ],
    );
  }
}

/// شاشة تحميل ناعمة: صورة متحركة (assets/loading/loading.gif) إن وُجدت،
/// وإلا شعار التطبيق ينبض بهدوء. تظهر بتلاشي تدريجي.
class LoadingView extends StatefulWidget {
  final double size;
  final String? message;
  final bool showMotto;
  const LoadingView({super.key, this.size = 96, this.message, this.showMotto = false});


  @override
  State<LoadingView> createState() => _LoadingViewState();
}

class _LoadingViewState extends State<LoadingView> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pulse = AnimatedBuilder(
      animation: c,
      builder: (_, child) {
        final t = Curves.easeInOut.transform(c.value);
        return Opacity(
          opacity: 0.65 + 0.35 * t,
          child: Transform.scale(scale: 0.94 + 0.06 * t, child: child),
        );
      },
      child: Brand(size: widget.size),
    );
    final visual = pulse;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
      builder: (_, v, child) => Opacity(opacity: v, child: child),
      child: Semantics(
        label: widget.message ?? 'جاري التحميل',
        liveRegion: true,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          visual,
          if (widget.message != null) ...[
            const SizedBox(height: 16),
            Text(widget.message!, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 15)),
          ],
          if (widget.showMotto) ...[
            const SizedBox(height: 20),
            Text(motto,
                textAlign: TextAlign.center,
                style: GoogleFonts.amiri(
                    fontSize: 20, fontWeight: FontWeight.bold, color: cs.primary)),
          ],
        ]),
      ),
    );
  }
}

/// شاشة البداية: الصورة المتحركة على خلفيتها الداكنة، ثم العبارة.
class BootSplash extends StatelessWidget {
  const BootSplash({super.key});

  static const bg = Color(0xFF161616);

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final gifW = (w * 0.85).clamp(200.0, 460.0);
    return Scaffold(
      backgroundColor: bg,
      body: Center(
        child: Semantics(
          label: 'جاري التحميل',
          liveRegion: true,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Image.asset(
              'assets/loading/loading.gif',
              width: gifW,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const LoadingView(size: 104),
            ),
            const SizedBox(height: 12),
            Text(
              motto,
              textAlign: TextAlign.center,
              style: GoogleFonts.amiri(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white.withOpacity(0.8),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// بطاقة قابلة للضغط: ترتفع عند مرور الفأرة، وتنكمش قليلاً عند الضغط.
class LiftTile extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final EdgeInsetsGeometry padding;
  const LiftTile({
    super.key,
    required this.child,
    this.onTap,
    this.color,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  State<LiftTile> createState() => _LiftTileState();
}

class _LiftTileState extends State<LiftTile> {
  bool hover = false, down = false;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(isWide(context) ? 16 : 20);
    return MouseRegion(
      cursor: widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() {
        hover = false;
        down = false;
      }),
      child: AnimatedScale(
        scale: down ? 0.98 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          transform: Matrix4.translationValues(0, hover ? -4 : 0, 0),
          decoration: BoxDecoration(
            color: widget.color ?? cardColor(context),
            borderRadius: r,
            boxShadow: softShadow(hover: hover),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: r,
            child: InkWell(
              borderRadius: r,
              onTap: widget.onTap,
              onTapDown: (_) => setState(() => down = true),
              onTapUp: (_) => setState(() => down = false),
              onTapCancel: () => setState(() => down = false),
              child: Padding(padding: widget.padding, child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}

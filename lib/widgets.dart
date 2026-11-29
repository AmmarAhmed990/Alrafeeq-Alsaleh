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
  const PageColumn({
    super.key,
    required this.children,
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
      ]);
    } else {
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(height: gap),
          children[i],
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
          Icon(Icons.format_quote, color: cs.secondary, size: 22),
          const SizedBox(width: 8),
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
        Icon(Icons.format_quote, color: cs.secondary, size: 28),
        const SizedBox(height: 4),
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

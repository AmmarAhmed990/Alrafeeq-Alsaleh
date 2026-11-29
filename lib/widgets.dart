import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'data.dart';

/// عمود بعرض أقصى مريح للقراءة، مع تمرير عمودي.
class PageColumn extends StatelessWidget {
  final List<Widget> children;
  const PageColumn({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: children.length,
            separatorBuilder: (_, __) => const SizedBox(height: 16),
            itemBuilder: (_, i) => children[i],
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

class Panel extends StatelessWidget {
  final Widget child;
  const Panel({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.outlineVariant),
      ),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(children: [
        Icon(Icons.format_quote, color: cs.primary, size: 28),
        const SizedBox(height: 4),
        Text(
          motto,
          textAlign: TextAlign.center,
          style: GoogleFonts.amiri(
            fontSize: 22,
            height: 1.7,
            fontWeight: FontWeight.bold,
            color: cs.onPrimaryContainer,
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

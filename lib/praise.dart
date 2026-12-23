import 'dart:async';

import 'package:flutter/material.dart';

import 'i18n.dart';
import 'sfx.dart';

OverlayEntry? _current;

/// «تم إتمام المهمة، كفو عليك»: يظهر وسط الشاشة نحو ثانيتين مع رنّة قصيرة ثم يختفي، ولا يمنع الضغط على ما تحته.
void showPraise(BuildContext context) {
  unawaited(playSfx('done.mp3', volume: 0.45));
  _current?.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Praise(onEnd: () {
      if (_current != entry) return; // ظهر تعبير أحدث وأزال هذا
      entry.remove();
      _current = null;
    }),
  );
  _current = entry;
  Overlay.of(context, rootOverlay: true).insert(entry);
}

class _Praise extends StatefulWidget {
  final VoidCallback onEnd;
  const _Praise({required this.onEnd});

  @override
  State<_Praise> createState() => _PraiseState();
}

class _PraiseState extends State<_Praise> with SingleTickerProviderStateMixin {
  late final AnimationController c;

  @override
  void initState() {
    super.initState();
    c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
      animationBehavior: AnimationBehavior.preserve, // يبقى وقت القراءة كاملاً حتى مع إيقاف الحركة في الجهاز
    )..forward().whenComplete(() {
        if (mounted) widget.onEnd();
      });
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final still = MediaQuery.disableAnimationsOf(context);
    final fade = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 10),
      TweenSequenceItem(tween: ConstantTween(1.0), weight: 74),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 16),
    ]).animate(c);
    final scale = still
        ? const AlwaysStoppedAnimation(1.0)
        : Tween(begin: 0.96, end: 1.0)
            .animate(CurvedAnimation(parent: c, curve: const Interval(0, 0.18, curve: Curves.easeOutCubic)));
    return IgnorePointer(
      child: Center(
        child: FadeTransition(
          opacity: fade,
          child: ScaleTransition(
            scale: scale,
            child: Semantics(
              liveRegion: true,
              child: Container(
                margin: const EdgeInsets.all(24),
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                decoration: BoxDecoration(
                  color: cs.primary,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withOpacity(0.18), blurRadius: 32, offset: const Offset(0, 12)),
                  ],
                ),
                child: DefaultTextStyle(
                  style: TextStyle(fontFamily: 'Tajawal', color: cs.onPrimary, height: 1.5),
                  textAlign: TextAlign.center,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.check_circle_rounded, size: 44, color: cs.onPrimary),
                    const SizedBox(height: 8),
                    Text(tr('تم إتمام المهمة'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                    Text(tr('كفو عليك'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

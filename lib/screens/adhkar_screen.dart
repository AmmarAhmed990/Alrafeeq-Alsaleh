import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../adhkar.dart';
import '../data.dart';
import '../progress.dart';
import '../responsive.dart';
import '../widgets.dart';
import '../i18n.dart';

/// صفحة أذكار: كل ذكر في بطاقة، والضغط عليها يعدّ التكرار حتى يكتمل.
class AdhkarScreen extends StatefulWidget {
  final AdhkarCategory category;
  const AdhkarScreen({super.key, required this.category});

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  late List<int> left = [for (final d in widget.category.items) d.count];

  void _tap(int i) => _set(i, left[i] - 1);

  void _set(int i, int n) {
    if (left[i] == 0) return;
    setState(() => left[i] = n);
    if (left[i] == 0) {
      HapticFeedback.mediumImpact();
      if (left.every((x) => x == 0)) {
        HapticFeedback.heavyImpact();
        logAdhkarDone(widget.category.id);
      }
    } else {
      HapticFeedback.selectionClick();
    }
  }

  /// «انتهيت» لكل الصفحة: تُحسب منجزة ولو لم يكمل العدد.
  void _finishAll() {
    setState(() => left = [for (final _ in left) 0]);
    HapticFeedback.heavyImpact();
    logAdhkarDone(widget.category.id);
  }

  void _reset() => setState(() => left = [for (final d in widget.category.items) d.count]);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = widget.category.items;
    final done = left.where((x) => x == 0).length;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(widget.category.title)),
        actions: [
          IconButton(tooltip: tr('إعادة العدّ'), onPressed: _reset, icon: Icon(Icons.restart_alt)),
          SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(4),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: items.isEmpty ? 0 : done / items.length),
            duration: Duration(milliseconds: 300),
            builder: (_, v, __) => LinearProgressIndicator(
              value: v,
              minHeight: 4,
              backgroundColor: cs.primaryContainer,
            ),
          ),
        ),
      ),
      body: PageColumn(children: [
        Text(
          trf('{0} · اضغط على الذكر لعدّ التكرار', [tr(widget.category.subtitle)]),
          style: TextStyle(color: cs.onSurfaceVariant),
        ),
        for (var i = 0; i < items.length; i++) _card(i, items[i]),
      ]),
      bottomNavigationBar: SafeArea(
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: SizedBox(
                height: 48,
                width: double.infinity,
                child: done == items.length
                    ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.check_circle, color: cs.primary),
                        const SizedBox(width: 8),
                        Text(tr('تقبّل الله منك'),
                            style: TextStyle(color: cs.primary, fontWeight: FontWeight.w500, fontSize: 18)),
                      ])
                    : OutlinedButton(
                        onPressed: _finishAll,
                        child: Text(trf('انتهيت من {0}', [tr(widget.category.title)])),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(int i, Dhikr d) {
    final cs = Theme.of(context).colorScheme;
    final finished = left[i] == 0;
    return AnimatedOpacity(
      duration: Duration(milliseconds: 250),
      opacity: finished ? 0.55 : 1,
      child: LiftTile(
        onTap: () => _tap(i),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (d.note != null) ...[
            Text(tr(d.note!),
                style: TextStyle(color: cs.secondary, fontWeight: FontWeight.w500, fontSize: 13)),
            SizedBox(height: 8),
          ],
          Text(
            d.text,
            style: GoogleFonts.amiri(fontSize: 20, height: 1.9, color: cs.onSurface),
          ),
          SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: Text(trSource(d.source),
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
            ),
            // الأعداد الكبيرة (١٠ فأكثر): يكفيه ما قاله منها
            if (d.count >= 10 && !finished)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: TextButton(onPressed: () => _set(i, 0), child: Text(tr('انتهيت'))),
              ),
            _CountRing(total: d.count, left: left[i]),
          ]),
        ]),
      ),
    );
  }
}

/// شبكة مواضيع الأذكار في الرئيسية.
/// صفحة كل الأذكار (من اختصار «الأذكار» في الرئيسية).
class AdhkarListScreen extends StatelessWidget {
  const AdhkarListScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('الأذكار والأدعية'))),
        body: PageColumn(children: [AdhkarTopics()]),
      );
}

class AdhkarTopics extends StatelessWidget {
  const AdhkarTopics({super.key});

  static const _icons = {
    'morning': Icons.wb_sunny_outlined,
    'evening': Icons.nights_stay_outlined,
    'sleep': Icons.bedtime_outlined,
    'adhan': Icons.mosque_outlined,
    'prayer': Icons.done_all_rounded,
    'ruqya': Icons.healing_outlined,
    'travel': Icons.flight_takeoff,
    'duas': Icons.volunteer_activism_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final wide = isWide(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(tr('الأذكار والأدعية'), style: tt.titleMedium),
      SizedBox(height: 12),
      GridView.builder(
        shrinkWrap: true,
        physics: NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: wide ? 220 : 200,
          mainAxisExtent: 118,
          crossAxisSpacing: wide ? 16 : 12,
          mainAxisSpacing: wide ? 16 : 12,
        ),
        itemCount: adhkarCategories.length,
        itemBuilder: (_, i) {
          final c = adhkarCategories[i];
          return LiftTile(
            padding: EdgeInsets.all(16),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => AdhkarScreen(category: c),
            )),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_icons[c.id] ?? Icons.menu_book, color: cs.primary, size: 22),
              ),
              Spacer(),
              Text(tr(c.title), style: TextStyle(fontWeight: FontWeight.w500, fontSize: 16)),
              Text(trf('{0} أذكار', [arNum(c.items.length)]),
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
            ]),
          );
        },
      ),
    ]);
  }
}

/// عدّاد التسبيح: حلقة تمتلئ بهدوء مع كل ضغطة، ثم علامة صح عند الاكتمال.
class _CountRing extends StatelessWidget {
  final int total, left;
  const _CountRing({required this.total, required this.left});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final finished = left == 0;
    final frac = total == 0 ? 1.0 : (total - left) / total;
    const size = 54.0;
    return Semantics(
      label: finished ? tr('اكتمل') : trf('بقي {0} من {1}', [arNum(left), arNum(total)]),
      child: AnimatedScale(
        // نبضة خفيفة عند الاكتمال
        scale: finished ? 1.08 : 1,
        duration: Duration(milliseconds: 260),
        curve: Curves.easeOutBack,
        child: SizedBox(
          width: size,
          height: size,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: frac),
            duration: Duration(milliseconds: 380),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => Stack(alignment: Alignment.center, children: [
              AnimatedContainer(
                duration: Duration(milliseconds: 260),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: finished ? cs.primary : cs.primaryContainer.withOpacity(0.5),
                ),
              ),
              SizedBox(
                width: size,
                height: size,
                child: CircularProgressIndicator(
                  value: v,
                  strokeWidth: 4,
                  strokeCap: StrokeCap.round,
                  color: cs.primary,
                  backgroundColor: Colors.transparent,
                ),
              ),
              AnimatedSwitcher(
                duration: Duration(milliseconds: 220),
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                child: finished
                    ? Icon(Icons.check_rounded, key: ValueKey('ok'), size: 26, color: cs.onPrimary)
                    : Text(
                        total == 1 ? tr('مرة') : arNum(left),
                        key: ValueKey(left),
                        style: TextStyle(
                          color: cs.onPrimaryContainer,
                          fontWeight: FontWeight.w500,
                          fontSize: total == 1 ? 13 : 16,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

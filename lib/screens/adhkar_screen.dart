import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../adhkar.dart';
import '../data.dart';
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

  void _tap(int i) {
    if (left[i] == 0) return;
    HapticFeedback.selectionClick();
    setState(() => left[i]--);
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
        if (done == items.length)
          Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(tr('تقبّل الله منك'),
                  style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold, fontSize: 18)),
            ),
          ),
      ]),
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
                style: TextStyle(color: cs.secondary, fontWeight: FontWeight.w700, fontSize: 13)),
            SizedBox(height: 8),
          ],
          Text(
            d.text,
            style: GoogleFonts.amiri(fontSize: 21, height: 1.9, color: cs.onSurface),
          ),
          SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: Text(trSource(d.source),
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
            ),
            AnimatedContainer(
              duration: Duration(milliseconds: 200),
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: finished ? cs.primary : cs.primaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: finished
                  ? Icon(Icons.check, size: 18, color: cs.onPrimary)
                  : Text(
                      d.count == 1 ? tr('مرة') : '${arNum(left[i])} / ${arNum(d.count)}',
                      style: TextStyle(
                        color: cs.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// شبكة مواضيع الأذكار في الرئيسية.
class AdhkarTopics extends StatelessWidget {
  const AdhkarTopics({super.key});

  static const _icons = {
    'morning': Icons.wb_sunny_outlined,
    'evening': Icons.nights_stay_outlined,
    'sleep': Icons.bedtime_outlined,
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
              Text(tr(c.title), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text(trf('{0} أذكار', [arNum(c.items.length)]),
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
            ]),
          );
        },
      ),
    ]);
  }
}

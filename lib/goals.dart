import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'calendar.dart' show gregorianMonths;
import 'data.dart';
import 'i18n.dart';
import 'progress.dart';
import 'widgets.dart';

// ---------- الأهداف (prefs 'goals' و 'goal_khatmas') ----------
// goals: [{"id": 1, "y": 2027, "t": "حفظ جزء عم", "d": false,
//          "months": [{"id": 2, "m": 1, "t": "سورة النبأ والنازعات", "d": true}]}]
// goal_khatmas: هدف عدد الختمات في السنة (الافتراضي ١)، ويُحسب تقدّمه من pages_log.

List<Map<String, dynamic>> loadGoals(SharedPreferences p) {
  try {
    final raw = p.getString('goals');
    if (raw == null) return [];
    return [
      for (final g in jsonDecode(raw) as List)
        {
          ...Map<String, dynamic>.from(g as Map),
          'months': [for (final m in (g['months'] as List? ?? const [])) Map<String, dynamic>.from(m as Map)],
        }
    ];
  } catch (_) {
    return [];
  }
}

/// «ختمة واحدة»، «ختمتان»، «٣ ختمات»، «١٢ ختمة».
String khatmasText(int n) {
  if (n == 1) return tr('ختمة واحدة');
  if (n == 2) return tr('ختمتان');
  if (n <= 10) return trf('{0} ختمات', [arNum(n)]);
  return trf('{0} ختمة', [arNum(n)]);
}

/// الصفحات المقروءة في سنة ميلادية (من سجل القراءة).
int pagesInYear(SharedPreferences p, int year) =>
    pagesLog(p).entries.where((e) => e.key.startsWith('$year-')).fold(0, (a, e) => a + e.value);

class GoalsScreen extends StatefulWidget {
  final SharedPreferences prefs;
  const GoalsScreen({super.key, required this.prefs});

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  late int year;
  List<Map<String, dynamic>> goals = [];
  SharedPreferences get p => widget.prefs;

  @override
  void initState() {
    super.initState();
    year = DateTime.now().year;
    goals = loadGoals(p);
  }

  Future<void> _save() async {
    await p.setString('goals', jsonEncode(goals));
    if (mounted) setState(() {});
  }

  int _newId() => DateTime.now().microsecondsSinceEpoch;

  Future<String?> _askText(String title, {String initial = ''}) async {
    final c = TextEditingController(text: initial);
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 80,
          decoration: InputDecoration(counterText: ''),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(c.text), child: Text(tr('حفظ'))),
        ],
      ),
    );
    c.dispose();
    final t = clip((r ?? '').trim(), 80);
    return t.isEmpty ? null : t;
  }

  Future<void> _addYearGoal() async {
    final t = await _askText(trf('هدف جديد لسنة {0}', [arNum(year)]));
    if (t == null) return;
    goals.add({'id': _newId(), 'y': year, 't': t, 'd': false, 'months': <Map<String, dynamic>>[]});
    await _save();
  }

  Future<void> _addMonthGoal(Map<String, dynamic> g) async {
    final now = DateTime.now();
    var month = year == now.year ? now.month : 1;
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(tr('هدف شهري')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<int>(
              value: month,
              items: [
                for (var m = 1; m <= 12; m++)
                  DropdownMenuItem(value: m, child: Text(tr(gregorianMonths[m - 1]))),
              ],
              onChanged: (v) => set(() => month = v ?? month),
            ),
            TextField(
              controller: c,
              autofocus: true,
              maxLength: 80,
              decoration: InputDecoration(hintText: tr('ماذا ستنجز في هذا الشهر؟'), counterText: ''),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('إلغاء'))),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(tr('حفظ'))),
          ],
        ),
      ),
    );
    final t = clip(c.text.trim(), 80);
    c.dispose();
    if (ok != true || t.isEmpty) return;
    (g['months'] as List).add({'id': _newId(), 'm': month, 't': t, 'd': false});
    (g['months'] as List).sort((a, b) => (a['m'] as int).compareTo(b['m'] as int));
    await _save();
  }

  Widget _khatmaGoal() {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final target = p.getInt('goal_khatmas') ?? 1;
    final pages = pagesInYear(p, year);
    final khatmas = pages / 604;
    final frac = (khatmas / target).clamp(0.0, 1.0);
    final now = DateTime.now();
    final left = (target * 604 - pages).clamp(0, 1 << 30);
    final daysLeft = year == now.year ? DateTime(year + 1).difference(DateTime(now.year, now.month, now.day)).inDays : 0;
    final perDay = daysLeft > 0 ? (left / daysLeft).ceil() : 0;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.menu_book, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(trf('ختمات سنة {0}', [arNum(year)]), style: tt.titleMedium)),
        ]),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(value: frac, minHeight: 10, backgroundColor: cs.primaryContainer),
        ),
        const SizedBox(height: 8),
        Text(trf('قرأت {0} صفحة · أنجزت {1} من {2}', [
          arNum(pages),
          arNum(double.parse(khatmas.toStringAsFixed(1))),
          khatmasText(target),
        ])),
        if (left > 0 && perDay > 0)
          Text(trf('لتصل لهدفك: حوالي {0} صفحة يومياً', [arNum(perDay)]),
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
        if (left == 0)
          Text(tr('بلغت هدفك. تقبّل الله منك.'), style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Text(tr('الهدف:'), style: tt.labelLarge),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final n in const [1, 2, 3, 4, 6, 12])
            ChoiceChip(
              label: Text(khatmasText(n)),
              selected: target == n,
              onSelected: (_) async {
                await p.setInt('goal_khatmas', n);
                if (mounted) setState(() {});
              },
            ),
        ]),
        const SizedBox(height: 6),
        Text(tr('يُحسب التقدّم تلقائياً من الصفحات التي تقرؤها في التطبيق.'),
            style: Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }

  Widget _goalCard(Map<String, dynamic> g) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final months = (g['months'] as List).cast<Map<String, dynamic>>();
    final now = DateTime.now();
    final doneN = months.where((m) => m['d'] == true).length;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Checkbox(
            value: g['d'] == true,
            onChanged: (v) {
              g['d'] = v ?? false;
              _save();
            },
          ),
          Expanded(
            child: Text('${g['t']}',
                style: tt.titleMedium?.copyWith(
                  decoration: g['d'] == true ? TextDecoration.lineThrough : null,
                )),
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'edit') {
                final t = await _askText(tr('تعديل الهدف'), initial: '${g['t']}');
                if (t != null) {
                  g['t'] = t;
                  await _save();
                }
              } else if (v == 'delete') {
                goals.remove(g);
                await _save();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text(tr('تعديل'))),
              PopupMenuItem(value: 'delete', child: Text(tr('حذف'))),
            ],
          ),
        ]),
        if (months.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 12, bottom: 4),
            child: Text(trf('أهداف الشهر: {0} من {1}', [arNum(doneN), arNum(months.length)]),
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
          ),
        for (final m in months)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 12),
            child: Row(children: [
              Checkbox(
                value: m['d'] == true,
                onChanged: (v) {
                  m['d'] = v ?? false;
                  _save();
                },
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: year == now.year && m['m'] == now.month ? cs.primaryContainer : cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(tr(gregorianMonths[(m['m'] as int) - 1]), style: const TextStyle(fontSize: 12)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text('${m['t']}',
                    style: TextStyle(decoration: m['d'] == true ? TextDecoration.lineThrough : null)),
              ),
              IconButton(
                tooltip: tr('حذف'),
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  months.remove(m);
                  _save();
                },
                icon: const Icon(Icons.close, size: 18),
              ),
            ]),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => _addMonthGoal(g),
            icon: const Icon(Icons.add, size: 18),
            label: Text(tr('هدف شهري')),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final yearGoals = goals.where((g) => g['y'] == year).toList();
    return Scaffold(
      appBar: AppBar(title: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.flag_outlined), SizedBox(width: 8), Text(tr('أهدافي'))])),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addYearGoal,
        icon: const Icon(Icons.add),
        label: Text(tr('هدف للسنة')),
      ),
      body: PageColumn(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(
            tooltip: tr('السنة السابقة'),
            onPressed: () => setState(() => year--),
            icon: const Icon(Icons.chevron_right),
          ),
          Text(trf('أهداف سنة {0}', [arNum(year)]), style: Theme.of(context).textTheme.titleLarge),
          IconButton(
            tooltip: tr('السنة التالية'),
            onPressed: () => setState(() => year++),
            icon: const Icon(Icons.chevron_left),
          ),
        ]),
        _khatmaGoal(),
        for (final g in yearGoals) _goalCard(g),
        if (yearGoals.isEmpty)
          Text(tr('أضف أهدافك لهذه السنة، ثم قسّم كل هدف إلى أهداف شهرية صغيرة. القليل الدائم خير من الكثير المنقطع.'),
              textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
        const SizedBox(height: 72),
      ]),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../appearance.dart';
import '../data.dart';
import '../i18n.dart';
import '../personal_wird.dart';
import '../progress.dart';
import '../responsive.dart';
import '../widgets.dart';
import 'reader_screen.dart';
import 'sign_in_screen.dart';

/// تبويب «الورد»: الختمة الشخصية أولاً («ختمتي»)، ثم بطاقة لكل ختمة جماعية،
/// ثم «اقرأ مع أهلك وأصحابك» لإنشاء مجموعة أو الانضمام لها.
/// الشخصية تُحسب بالتقدّم (personal_wird.dart)، والجماعية بالتاريخ (planFor).
class WirdScreen extends StatefulWidget {
  final SharedPreferences prefs;
  final List<String> groups;
  final Map<String, String> names;
  final ValueChanged<String> onOpenGroup;
  final VoidCallback onAddGroup;
  const WirdScreen({
    super.key,
    required this.prefs,
    required this.groups,
    required this.names,
    required this.onOpenGroup,
    required this.onAddGroup,
  });

  @override
  State<WirdScreen> createState() => _WirdScreenState();
}

class _WirdScreenState extends State<WirdScreen> {
  SharedPreferences get p => widget.prefs;
  String get today => dateKey(DateTime.now());
  int pick = 4; // العدد المختار قبل بدء الختمة
  Map<String, Map<String, dynamic>> info = {}; // بيانات كل مجموعة (العدد، البداية)
  Set<String> doneGroups = {};

  @override
  void initState() {
    super.initState();
    _loadGroups();
  }

  @override
  void didUpdateWidget(WirdScreen old) {
    super.didUpdateWidget(old);
    if (old.groups.join(',') != widget.groups.join(',')) _loadGroups();
  }

  Future<void> _loadGroups() async {
    final codes = widget.groups;
    if (codes.isEmpty) return;
    try {
      final sb = Supabase.instance.client;
      final uid = sb.auth.currentUser?.id;
      final rows = await sb
          .from('groups')
          .select('code,name,pages_per_day,start_date,total_pages')
          .inFilter('code', codes);
      final done = uid == null
          ? const []
          : await sb.from('completions').select('group_code').eq('user_id', uid).eq('day', today).inFilter('group_code', codes);
      if (!mounted) return;
      setState(() {
        info = {for (final r in rows) '${r['code']}': Map<String, dynamic>.from(r)};
        doneGroups = {for (final r in done) '${r['group_code']}'};
      });
    } catch (_) {}
  }

  // ---------- ختمتي ----------

  Future<void> _start() async {
    if (!await requireSignIn(context, reason: tr('سجّل دخولك لتبدأ ختمتك، ويُحفظ تقدّمك في حسابك.'))) return;
    if (!mounted) return;
    await setPersonalPpd(p, today, pick);
    if (!mounted) return;
    setState(() {});
    _read();
  }

  Future<void> _read() async {
    final pl = personalPlan(p, today);
    if (pl == null) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ReaderScreen(
        from: pl.from,
        to: pl.to,
        alreadyDone: pl.doneToday,
        onMarkDone: _markDone,
        prefs: p,
      ),
    ));
    if (mounted) setState(() {});
  }

  /// «أكمل القراءة»: ورد إضافي بعد إنهاء ورد اليوم.
  Future<void> _readMore() async {
    final pl = personalPlan(p, today);
    if (pl == null || !pl.canContinue) return;
    final to = pl.extraTo;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ReaderScreen(
        from: pl.extraFrom,
        to: to,
        onMarkDone: () async {
          final n = await markPersonalExtra(p, today, to);
          if (n > 0) await logPages(p, n);
        },
        prefs: p,
      ),
    ));
    if (mounted) setState(() {});
  }

  Future<void> _markDone() async {
    final n = await markPersonalDone(p, today);
    if (n > 0) await logPages(p, n);
    if (mounted) setState(() {});
  }

  Future<void> _stop() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('إيقاف ختمتك؟')),
        content: Text(tr('سيُحذف تقدّمك في هذه الختمة، وتبدأ من الصفحة الأولى إذا بدأت من جديد.')),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: Text(tr('إيقاف'))),
        ],
      ),
    );
    if (ok != true) return;
    await setPersonalPpd(p, today, null);
    if (mounted) setState(() {});
  }

  Widget _picker() {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(tr('كم صفحة تقرأ يومياً؟'), style: tt.titleSmall),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final n in const [1, 2, 4, 10, 20])
          ChoiceChip(
            label: Text(arNum(n)),
            selected: pick == n,
            onSelected: (_) => setState(() => pick = n),
          ),
      ]),
      const SizedBox(height: 8),
      Text(trf('تخلص الختمة في {0} يوم (المصحف ٦٠٤ صفحة)', [arNum((604 / pick).ceil())]),
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
      const SizedBox(height: 14),
      FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
        onPressed: _start,
        icon: const Icon(Icons.menu_book),
        label: Text(tr('ابدأ ختمتي')),
      ),
    ]);
  }

  Widget _personal() {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final pl = personalPlan(p, today);
    Widget body;
    if (pl == null) {
      body = _picker();
    } else if (!pl.active) {
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('أكملت ختمتك. تقبل الله منك. ابدأ ختمة جديدة:'), style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        _picker(),
      ]);
    } else {
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(trf('ورد اليوم: صفحة {0} إلى {1}', [arNum(pl.from), arNum(pl.to)]),
                style: TextStyle(color: cs.primary, fontWeight: FontWeight.w800, fontSize: 17)),
          ),
          Icon(pl.doneToday ? Icons.check_circle : Icons.radio_button_unchecked,
              color: pl.doneToday ? cs.primary : cs.outline),
        ]),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(value: pl.read / 604, minHeight: 8, backgroundColor: cs.primaryContainer),
        ),
        const SizedBox(height: 6),
        Text(trf('قرأت {0} من ٦٠٤ صفحة', [arNum(pl.read)]),
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
        const SizedBox(height: 12),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          onPressed: _read,
          icon: Icon(pl.doneToday ? Icons.check_circle : Icons.menu_book),
          label: Text(pl.doneToday ? tr('أنهيت وردك اليوم') : tr('اقرأ وردك')),
        ),
        if (pl.canContinue) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _readMore,
            icon: const Icon(Icons.add),
            label: Text(trf('عندك نشاط؟ أكمل: صفحة {0} إلى {1}', [arNum(pl.extraFrom), arNum(pl.extraTo)])),
          ),
        ],
        const SizedBox(height: 6),
        Row(children: [
          Text(tr('الصفحات في اليوم: ')),
          DropdownButton<int>(
            value: const [1, 2, 3, 4, 5, 6, 8, 10, 15, 20].contains(pl.ppd) ? pl.ppd : null,
            hint: Text(arNum(pl.ppd)),
            items: [
              for (final n in const [1, 2, 3, 4, 5, 6, 8, 10, 15, 20])
                DropdownMenuItem(value: n, child: Text(arNum(n)))
            ],
            onChanged: (n) async {
              await setPersonalPpd(p, today, n);
              if (mounted) setState(() {});
            },
          ),
          const Spacer(),
          TextButton(onPressed: _stop, child: Text(tr('إيقاف'))),
        ]),
      ]);
    }
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.person_outline, color: cs.primary),
          const SizedBox(width: 8),
          Text(tr('ختمتي'), style: tt.titleMedium),
        ]),
        const SizedBox(height: 12),
        body,
      ]),
    );
  }

  // ---------- الختمات الجماعية ----------

  Widget _groupCard(String c) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final g = info[c];
    String line = '';
    if (g != null) {
      final pl = planFor(
          {'startDate': g['start_date'], 'pagesPerDay': g['pages_per_day'], 'totalPages': g['total_pages'] ?? 604}, today);
      line = pl == null
          ? ''
          : switch (pl.state) {
              PlanState.before => tr('لم تبدأ بعد'),
              PlanState.finished => tr('اكتملت الختمة'),
              PlanState.active => trf('اليوم: صفحة {0} إلى {1}', [arNum(pl.from), arNum(pl.to)]),
            };
    }
    final done = doneGroups.contains(c);
    return LiftTile(
      onTap: () => widget.onOpenGroup(c),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(12)),
          child: Icon(Icons.groups, color: cs.onPrimaryContainer),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${g?['name'] ?? widget.names[c] ?? c}', style: tt.titleMedium),
            if (line.isNotEmpty) Text(line, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
          ]),
        ),
        if (done) Icon(Icons.check_circle, color: cs.primary),
        const SizedBox(width: 4),
        const Icon(Icons.chevron_left),
      ]),
    );
  }

  Widget _addCard() {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return LiftTile(
      onTap: widget.onAddGroup,
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            border: Border.all(color: cs.primary.withOpacity(0.5)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(Icons.add, color: cs.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('اقرأ مع أهلك وأصحابك'), style: tt.titleMedium),
            Text(tr('أنشئ ختمة جماعية أو انضم برمز'), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
          ]),
        ),
        const Icon(Icons.chevron_left),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final title = Row(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.menu_book_outlined),
      const SizedBox(width: 8),
      Text(tr('الورد')),
    ]);
    return Scaffold(
      appBar: isWide(context)
          ? null
          : AppBar(
              title: title,
              actions: [
                LangSwitch(),
                const SizedBox(width: 8),
                ThemeSwitch(),
                IconButton(
                  tooltip: tr('ما هي الختمة الجماعية؟'),
                  onPressed: () => showKhatmaInfo(context),
                  icon: const Icon(Icons.help_outline),
                ),
                const SizedBox(width: 4),
              ],
            ),
      body: RefreshIndicator(
        onRefresh: _loadGroups,
        child: PageColumn(children: [
          if (isWide(context))
            Row(children: [
              Expanded(child: DefaultTextStyle(style: tt.headlineSmall!.copyWith(fontWeight: FontWeight.bold), child: title)),
              KhatmaInfoChip(),
            ]),
          _personal(),
          Text(tr('الختمات الجماعية'), style: tt.titleMedium),
          for (final c in widget.groups) _groupCard(c),
          _addCard(),
        ]),
      ),
    );
  }
}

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

/// تبويب «الورد»: يبدأ بشرح مختصر جنباً لجنب (الورد يميناً، والختمة الجماعية يساراً، وتحت كل واحد خطواته).
/// من بدأ ختمة أو انضم لمجموعة يستطيع طيّ الشرح وفتحه من سطر واحد ثابت أعلى الصفحة (prefs 'wird_steps_hidden').
/// تحته: الختمة الشخصية أولاً («ختمتي»)، ثم بطاقة لكل ختمة جماعية،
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
      final [rows, done] = await Future.wait([
        sb.from('groups').select('code,name,pages_per_day,start_date,total_pages').inFilter('code', codes),
        if (uid == null)
          Future.value(<Map<String, dynamic>>[])
        else
          sb.from('completions').select('group_code').eq('user_id', uid).eq('day', today).inFilter('group_code', codes),
      ]);
      if (!mounted) return;
      setState(() {
        info = {for (final r in rows) '${r['code']}': Map<String, dynamic>.from(r)};
        doneGroups = {for (final r in done) '${r['group_code']}'};
      });
    } catch (_) {}
  }

  // ---------- الشرح ----------

  static const _hiddenKey = 'wird_steps_hidden';

  Future<void> _setStepsHidden(bool v) async {
    await p.setBool(_hiddenKey, v);
    if (mounted) setState(() {});
  }

  /// بطاقتان جنباً لجنب: «الورد» و«الختمة الجماعية»، وتحت كل واحدة ٣ خطوات وزر.
  Widget _steps({required bool personal}) {
    final cs = Theme.of(context).colorScheme;
    final wide = isWide(context);
    Widget card(IconData icon, String title, String sub, List<String> steps, Widget button) => Container(
          padding: EdgeInsets.all(wide ? 24 : 16),
          decoration: BoxDecoration(
            color: cardColor(context),
            borderRadius: BorderRadius.circular(kRadius),
            border: hairline(context),
            boxShadow: softShadow(),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Icon(icon, size: 32, color: cs.primary),
            const SizedBox(height: 8),
            Text(title,
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            Text(sub, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
            const SizedBox(height: 16),
            for (final (i, s) in steps.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  StarNumber(arNum(i + 1), size: 28),
                  const SizedBox(width: 8),
                  Expanded(child: Text(s, style: const TextStyle(fontSize: 15, height: 1.5))),
                ]),
              ),
            const Spacer(),
            const SizedBox(height: 4),
            button,
          ]),
        );
    final style = FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(46),
      padding: const EdgeInsets.symmetric(horizontal: 8),
    );
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: card(
            Icons.person_outline,
            tr('الورد'),
            tr('تقرأ لوحدك'),
            [
              tr('اختر كم صفحة تقرأ كل يوم'),
              tr('اقرأ ورد اليوم'),
              tr('اضغط «أنهيت وردي»، وغداً تكمل من حيث وقفت'),
            ],
            FilledButton(
              style: style,
              onPressed: personal ? _read : _openPicker,
              child: Text(personal ? tr('اقرأ وردك') : tr('ابدأ ختمتي')),
            ),
          ),
        ),
        SizedBox(width: wide ? 20 : 12),
        Expanded(
          child: card(
            Icons.groups_outlined,
            tr('الختمة الجماعية'),
            tr('مع أهلك وأصحابك'),
            [
              tr('أنشئ مجموعة أو انضم برابط'),
              tr('كلكم تقرؤون نفس ورد اليوم'),
              tr('تظهر علامة صح لمن أنهى، وتذكّر من تأخر'),
            ],
            FilledButton(
              style: style,
              onPressed: widget.onAddGroup,
              child: Text(tr('أنشئ أو انضم')),
            ),
          ),
        ),
      ]),
    );
  }

  /// سطر هادئ في مكان الشرح نفسه: يطويه ويفتحه، فيعرف من أخفاه أين يجده.
  Widget _stepsFold({required bool personal, required bool hidden}) {
    final cs = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Semantics(
        button: true,
        expanded: !hidden,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _setStepsHidden(!hidden),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: hairline(context)),
            child: Row(children: [
              Icon(Icons.help_outline, size: 20, color: cs.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(hidden ? tr('شرح الورد والختمة الجماعية') : tr('إخفاء الشرح'),
                    style: TextStyle(fontSize: 15, color: cs.onSurfaceVariant)),
              ),
              Icon(hidden ? Icons.expand_more : Icons.expand_less, color: cs.onSurfaceVariant),
            ]),
          ),
        ),
      ),
      AnimatedSize(
        duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 1 : 220),
        curve: Curves.easeOut,
        alignment: Alignment.topCenter,
        child: hidden
            ? const SizedBox(width: double.infinity)
            : Padding(padding: const EdgeInsets.only(top: 12), child: _steps(personal: personal)),
      ),
    ]);
  }

  // ---------- ختمتي ----------

  Future<void> _start() async {
    if (!await requireSignIn(context, reason: tr('سجّل دخولك لتبدأ ختمتك، ويُحفظ تقدّمك في حسابك'))) return;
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
        content: Text(tr('سيُحذف تقدّمك في هذه الختمة، وتبدأ من الصفحة الأولى إذا بدأت من جديد')),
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

  /// «ابدأ ختمتي» من بطاقة الشرح: نافذة اختيار عدد الصفحات.
  Future<void> _openPicker() async {
    final go = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: cardColor(context),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: StatefulBuilder(
            builder: (_, set) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _picker(refresh: () => set(() {}), onStart: () => Navigator.of(c).pop(true)),
            ]),
          ),
        ),
      ),
    );
    if (go == true && mounted) await _start();
  }

  Widget _picker({VoidCallback? refresh, VoidCallback? onStart}) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(tr('كم صفحة تقرأ يومياً؟'), style: tt.titleSmall),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final n in const [1, 2, 4, 10, 20])
          ChoiceChip(
            label: Text(arNum(n)),
            selected: pick == n,
            onSelected: (_) {
              setState(() => pick = n);
              refresh?.call();
            },
          ),
      ]),
      const SizedBox(height: 8),
      Text(trf('تخلص الختمة في {0} يوم (المصحف ٦٠٤ صفحة)', [arNum((604 / pick).ceil())]),
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
      const SizedBox(height: 16),
      FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
        onPressed: onStart ?? _start,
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
        Text(tr('أكملت ختمتك. تقبل الله منك. ابدأ ختمة جديدة:'), style: TextStyle(color: cs.primary, fontWeight: FontWeight.w500)),
        const SizedBox(height: 12),
        _picker(),
      ]);
    } else {
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(trf('ورد اليوم: صفحة {0} إلى {1}', [arNum(pl.from), arNum(pl.to)]),
                style: TextStyle(color: cs.primary, fontWeight: FontWeight.w500, fontSize: 16)),
          ),
          Icon(pl.doneToday ? Icons.check_circle : Icons.radio_button_unchecked,
              color: pl.doneToday ? cs.primary : cs.outline),
        ]),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(value: pl.read / 604, minHeight: 8, backgroundColor: cs.primaryContainer),
        ),
        const SizedBox(height: 8),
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
        const SizedBox(height: 8),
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
        const Icon(Icons.chevron_right),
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
        const Icon(Icons.chevron_right),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final started = personalPlan(p, today) != null;
    // من لم يبدأ شيئاً يرى الشرح دائماً؛ ومن بدأ يستطيع إخفاءه
    final canHide = started || widget.groups.isNotEmpty;
    final hidden = canHide && (p.getBool(_hiddenKey) ?? false);
    final active = personalPlan(p, today)?.active ?? false;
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
                // مع سطر الشرح تكفي وسيلة واحدة، وشرح الختمة موجود أيضاً في صفحة المجموعة
                if (canHide)
                  const SizedBox(width: 16)
                else ...[
                  IconButton(
                    tooltip: tr('ما هي الختمة الجماعية؟'),
                    onPressed: () => showKhatmaInfo(context),
                    icon: const Icon(Icons.help_outline),
                  ),
                  const SizedBox(width: 4),
                ],
              ],
            ),
      body: RefreshIndicator(
        onRefresh: _loadGroups,
        child: PageColumn(children: [
          if (isWide(context))
            Row(children: [
              Expanded(child: DefaultTextStyle(style: tt.headlineSmall!.copyWith(fontWeight: FontWeight.w500), child: title)),
              if (!canHide) KhatmaInfoChip(),
            ]),
          canHide ? _stepsFold(personal: active, hidden: hidden) : _steps(personal: active),
          if (started || hidden) _personal(),
          if (hidden || widget.groups.isNotEmpty) Text(tr('الختمات الجماعية'), style: tt.titleMedium),
          for (final c in widget.groups) _groupCard(c),
          if (hidden) _addCard(),
        ]),
      ),
    );
  }
}

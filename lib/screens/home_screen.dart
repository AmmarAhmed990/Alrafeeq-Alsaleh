import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../appearance.dart';
import '../calendar.dart';
import '../goals.dart';
import '../home_parts.dart';

import '../data.dart';
import '../progress.dart';
import '../praise.dart';
import '../prayer.dart';
import '../responsive.dart';
import '../widgets.dart';
import '../daily_tasks.dart';
import '../notifier.dart';
import '../suggestions.dart';
import '../task_link.dart';
import '../qibla.dart';
import '../quiz.dart';
import 'hadith_screen.dart';
import '../personal_wird.dart';
import '../web_push.dart';
import '../web_push_card.dart';
import '../adhkar.dart';
import '../surahs.dart';
import 'adhkar_screen.dart';
import 'rafeeq_screen.dart';
import 'reader_screen.dart';
import '../i18n.dart';

/// الصفحة الرئيسية: تقدم الورد اليومي + المهام.
class HomeScreen extends StatefulWidget {
  final SharedPreferences prefs;
  final VoidCallback onGoAccount;
  final VoidCallback? onGoGroup;
  const HomeScreen({super.key, required this.prefs, required this.onGoAccount, this.onGoGroup});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final taskC = TextEditingController();
  SharedPreferences get p => widget.prefs;
  String get today => dateKey(DateTime.now());

  List<Map<String, dynamic>> _tasks = [];

  @override
  void initState() {
    super.initState();
    WebPush.refresh(); // هل تظهر بطاقة «فعّل التذكيرات» (الويب فقط)
    // المهام اليومية المتكررة (أذكار الصباح…): تُضاف من الساعة ٦ صباحاً
    ensureDailyTasks(p).then((changed) {
      if (!changed) return;
      unawaited(Notifier.tasksChanged(p));
      if (mounted) setState(_loadTasks);
    });
    _loadTasks();
    rafeeqTick.addListener(_onRafeeq);
    tasksTick.addListener(_onTasksDone);
  }

  /// رفيق أضاف مهمة أو غيّر شيئاً (حتى بعد إغلاق محادثته): نعيد قراءة المهام.
  void _onRafeeq() {
    if (mounted) setState(_loadTasks);
  }

  /// أنهى الأذكار أو الورد من مكانه: مهمته صارت منجزة، ولا حاجة لتذكيره بها.
  void _onTasksDone() {
    unawaited(Notifier.tasksChanged(p));
    _onRafeeq();
  }

  void _loadTasks() {
    try {
      final raw = p.getString('tasks');
      if (raw != null) {
        _tasks = [for (final e in jsonDecode(raw) as List) Map<String, dynamic>.from(e as Map)];
      }
    } catch (_) {
      _tasks = [];
    }
  }

  @override
  void dispose() {
    rafeeqTick.removeListener(_onRafeeq);
    tasksTick.removeListener(_onTasksDone);
    taskC.dispose();
    super.dispose();
  }

  Future<void> _saveTasks() async {
    await p.setString('tasks', jsonEncode(_tasks));
    unawaited(Notifier.tasksChanged(p));
    if (mounted) setState(() {});
  }

  void _snack(String msg, {SnackBarAction? action}) {
    final m = ScaffoldMessenger.of(context);
    m.hideCurrentSnackBar();
    m.showSnackBar(SnackBar(
      content: Text(msg),
      action: action,
      duration: Duration(seconds: 3),
    ));
  }

  /// يضيف المهمة. يرجع true إذا أُضيفت.
  bool _addTask([String? text]) {
    final t = clip((text ?? taskC.text).trim(), 80);
    if (t.isEmpty) return false;
    _tasks.insert(0, {'id': DateTime.now().microsecondsSinceEpoch, 't': t, 'd': false});
    taskC.clear();
    _saveTasks();
    _snack(tr('تمت إضافة المهمة'));
    return true;
  }

  void _addSuggestion(Suggestion s) {
    // 'daily': تنتهي بنهاية يومها، فلا يبقى «صيام الاثنين» يوم الثلاثاء
    _tasks.insert(0, {
      'id': DateTime.now().microsecondsSinceEpoch,
      't': tr(s.task),
      'd': false,
      'daily': s.day,
      if (s.day != today) 'due': s.day,
    });
    _saveTasks();
    _snack(tr('تمت إضافة المهمة'));
  }

  /// اقتراح يناسب التاريخ والوقت (الكهف يوم الجمعة، صيام الاثنين…): يُضاف بضغطة أو يُخفى اليوم.
  Widget _suggestionRow(Suggestion s) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: EdgeInsets.only(top: 12),
      padding: EdgeInsetsDirectional.fromSTEB(12, 8, 4, 8),
      decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Icon(Icons.lightbulb_outline, size: 20, color: cs.secondary),
        SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(s.task), style: TextStyle(fontWeight: FontWeight.w500, color: cs.onSecondaryContainer)),
            Text(trf('اقتراح · {0}', [tr(s.reason)]),
                style: TextStyle(fontSize: 13, color: cs.onSecondaryContainer.withOpacity(0.8))),
          ]),
        ),
        TextButton(onPressed: () => _addSuggestion(s), child: Text(tr('أضف'))),
        IconButton(
          tooltip: tr('إخفاء اليوم'),
          icon: Icon(Icons.close, size: 18, color: cs.onSecondaryContainer.withOpacity(0.8)),
          onPressed: () async {
            await hideSuggestions(p);
            if (mounted) setState(() {});
          },
        ),
      ]),
    );
  }

  void _removeTask(Map<String, dynamic> t) {
    final i = _tasks.indexOf(t);
    if (i < 0) return;
    _tasks.removeAt(i);
    _saveTasks();
    _snack(tr('تم حذف المهمة'),
        action: SnackBarAction(
          label: tr('تراجع'),
          onPressed: () {
            _tasks.insert(i.clamp(0, _tasks.length), t);
            _saveTasks();
          },
        ));
  }

  Future<void> _openAddSheet() async {
    final c = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: cardColor(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            16, 4, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('مهمة جديدة'), style: Theme.of(ctx).textTheme.titleMedium),
            SizedBox(height: 16),
            TextField(
              controller: c,
              autofocus: true,
              maxLength: 80,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) {
                if (_addTask(c.text)) Navigator.of(ctx).pop();
              },
              decoration: InputDecoration(hintText: tr('ماذا تريد أن تنجز؟'), counterText: ''),
            ),
            SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: Size.fromHeight(52)),
              onPressed: () {
                if (_addTask(c.text)) Navigator.of(ctx).pop();
              },
              child: Text(tr('إضافة')),
            ),
          ],
        ),
      ),
    );
    c.dispose();
  }

  // ---- الورد الشخصي ----
  List<String> get doneDays => p.getStringList('pw_done') ?? [];

  int _streak() {
    final days = doneDays.toSet();
    var k = days.contains(today) ? today : addDays(today, -1);
    var n = 0;
    while (days.contains(k)) {
      n++;
      k = addDays(k, -1);
    }
    return n;
  }

  Future<void> _markDone({int? pages}) async {
    final n = await markPersonalDone(p, today, pages: pages);
    if (n > 0) await logPages(p, n);
    if (mounted) setState(() {});
  }

  /// «يوم صعب»: صفحة واحدة فقط تحسب ورد اليوم حتى لا تنقطع السلسلة.
  Future<void> _hardDay(PersonalPlan pl) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ReaderScreen(
        from: pl.from,
        to: pl.from,
        alreadyDone: false,
        onMarkDone: () => _markDone(pages: 1),
        prefs: p,
      ),
    ));
    if (mounted) setState(() {});
  }

  /// بعد إنهاء ورد اليوم: «أكمل» إن وجد نشاطاً، فيبدأ ورد الغد بعد ما قرأه.
  Widget _moreButton(PersonalPlan pl) => Align(
        alignment: AlignmentDirectional.center,
        child: TextButton.icon(
          onPressed: () async {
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
          },
          icon: Icon(Icons.add, size: 18),
          label: Text(trf('عندك نشاط؟ أكمل: صفحة {0} إلى {1}', [arNum(pl.extraFrom), arNum(pl.extraTo)])),
        ),
      );

  Widget _hardDayButton(PersonalPlan pl) => Align(
        alignment: AlignmentDirectional.center,
        child: TextButton.icon(
          onPressed: () => _hardDay(pl),
          icon: Icon(Icons.spa_outlined, size: 18),
          label: Text(tr('يوم صعب؟ اقرأ صفحة واحدة فقط')),
        ),
      );

  Widget _wirdCard() {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final ppd = p.getInt('pw_ppd');
    if (ppd == null) {
      return Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.menu_book, color: cs.primary),
            SizedBox(width: 8),
            Text(tr('وردك اليومي'), style: tt.titleMedium),
          ]),
          SizedBox(height: 8),
          Text(tr('اختر عدد الصفحات التي تريد قراءتها كل يوم لنتابع تقدمك')),
          SizedBox(height: 12),
          FilledButton(onPressed: widget.onGoAccount, child: Text(tr('حدد وردك'))),
          _groupToday(),
        ]),
      );
    }
    final pl = personalPlan(p, today)!;
    final done = pl.doneToday;
    final daysDone = doneDays.length;
    final pagesRead = pl.read;
    final frac = pagesRead / 604;
    final active = pl.active;
    final pct = (frac * 100).round();
    if (!isWide(context)) {
      return Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.menu_book, color: cs.primary),
            SizedBox(width: 8),
            Expanded(child: Text(tr('وردك اليوم'), style: tt.titleMedium)),
            Icon(done ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 22, color: done ? cs.primary : cs.outline),
          ]),
          SizedBox(height: 8),
          Text(
            active ? trf('صفحة {0} إلى {1}', [arNum(pl.from), arNum(pl.to)]) : tr('لا يوجد ورد اليوم'),
            style: tt.titleLarge?.copyWith(color: cs.primary, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 16),
          Semantics(
            label: trf('أنجزت {0} بالمئة من الختمة', [arNum(pct)]),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: frac),
                duration: Duration(milliseconds: 600),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => LinearProgressIndicator(
                  value: v,
                  minHeight: 10,
                  backgroundColor: cs.primaryContainer,
                ),
              ),
            ),
          ),
          SizedBox(height: 8),
          Row(children: [
            Text(trf('{0} من ٦٠٤ صفحة · {1}٪', [arNum(pagesRead), arNum(pct)]),
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
            Spacer(),
            Icon(Icons.local_fire_department_outlined, size: 18, color: cs.secondary),
            SizedBox(width: 4),
            Text(arNum(_streak()), style: TextStyle(fontWeight: FontWeight.w500)),
          ]),
          if (active) ...[
            SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ReaderScreen(
                    from: pl.from,
                    to: pl.to,
                    alreadyDone: done,
                    onMarkDone: _markDone,
                    prefs: p,
                  ),
                ));
                if (mounted) setState(() {});
              },
              icon: Icon(done ? Icons.check : Icons.menu_book),
              label: Text(done ? tr('راجع وردك') : tr('اقرأ وردك')),
              style: FilledButton.styleFrom(minimumSize: Size.fromHeight(52)),
            ),
            if (!done && pl.to > pl.from) _hardDayButton(pl),
            if (pl.canContinue) _moreButton(pl),
          ],
          _groupToday(),
        ]),
      );
    }
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.menu_book, color: cs.primary),
          SizedBox(width: 8),
          Text(tr('تقدمك في وردك'), style: tt.titleMedium),
        ]),
        SizedBox(height: 16),
        Row(children: [
          Semantics(
            label: trf('أنجزت {0} بالمئة من الختمة', [arNum(pct)]),
            child: SizedBox(
              width: 104,
              height: 104,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox(
                  width: 104,
                  height: 104,
                  child: CircularProgressIndicator(
                    value: frac,
                    strokeWidth: 10,
                    strokeCap: StrokeCap.round,
                    backgroundColor: cs.primaryContainer,
                  ),
                ),
                Text(trf('{0}٪', [arNum(pct)]),
                    style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
          SizedBox(width: 20),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('ورد اليوم'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
              SizedBox(height: 4),
              Text(
                active ? trf('صفحة {0} إلى {1}', [arNum(pl.from), arNum(pl.to)]) : tr('لا يوجد ورد اليوم'),
                style: tt.titleMedium?.copyWith(color: cs.primary, fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 8),
              Row(children: [
                Icon(done ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 20, color: done ? cs.primary : cs.outline),
                SizedBox(width: 8),
                Text(done ? tr('أنهيت وردك اليوم') : tr('لم تنهِ ورد اليوم بعد')),
              ]),
            ]),
          ),
        ]),
        SizedBox(height: 16),
        Row(children: [
          _stat(Icons.local_fire_department_outlined, arNum(_streak()), tr('أيام متتالية')),
          SizedBox(width: 8),
          _stat(Icons.event_available_outlined, arNum(daysDone), tr('أيام الإنجاز')),
          SizedBox(width: 8),
          _stat(Icons.auto_stories_outlined, arNum(pagesRead), tr('صفحة مقروءة')),
        ]),
        if (active) ...[
          SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => ReaderScreen(
                  from: pl.from,
                  to: pl.to,
                  alreadyDone: done,
                  onMarkDone: _markDone,
                  prefs: p,
                ),
              ));
              if (mounted) setState(() {});
            },
            icon: Icon(done ? Icons.check : Icons.menu_book),
            label: Text(done ? tr('راجع وردك') : tr('اقرأ وردك')),
            style: FilledButton.styleFrom(minimumSize: Size.fromHeight(52)),
          ),
          if (!done && pl.to > pl.from) _hardDayButton(pl),
          if (pl.canContinue) _moreButton(pl),
        ],
        _groupToday(),
      ]),
    );
  }

  Widget _groupToday() => GroupToday(prefs: p, onOpen: widget.onGoGroup ?? () {});

  Widget _stat(IconData icon, String value, String label) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: cs.primaryContainer.withOpacity(0.6),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(children: [
          Icon(icon, size: 22, color: cs.primary),
          SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
          Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 13)),
        ]),
      ),
    );
  }

  Future<void> _donate() async {
    final ok = await launchUrl(Uri.parse('https://ehsan.sa/'), mode: LaunchMode.externalApplication);
    if (!ok && mounted) _snack(tr('تعذّر فتح منصة إحسان'));
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  /// يوزّع قائمتين على عمودي PageColumn (العناصر الزوجية في العمود الأول).
  List<Widget> _interleave(List<Widget> a, List<Widget> b) => [
        for (var i = 0; i < a.length || i < b.length; i++) ...[
          i < a.length ? a[i] : SizedBox.shrink(),
          i < b.length ? b[i] : SizedBox.shrink(),
        ],
      ];

  /// التبرع: سطر صغير بدل بطاقة.
  Widget _donateLine() {
    final cs = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // يبدو كزر/رابط واضح يفتح منصة إحسان
      Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 420),
          child: OutlinedButton(
            onPressed: _donate,
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              side: BorderSide(color: cs.secondary, width: 1.4),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            child: Row(children: [
              Icon(Icons.volunteer_activism_outlined, color: cs.secondary),
              SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('تبرّع عبر منصة إحسان'),
                      style: TextStyle(fontWeight: FontWeight.w500, color: cs.onSurface)),
                  Text(tr('المنصة الوطنية للعمل الخيري · ehsan.sa'),
                      style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                ]),
              ),
              Icon(Icons.open_in_new, size: 18, color: cs.secondary),
            ]),
          ),
        ),
      ),
      SizedBox(height: 12),
      Text(tr(motto), textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
    ]);
  }

  Future<void> _openGoals() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GoalsScreen(prefs: p)));
    if (mounted) setState(() {});
  }

  Future<void> _openCalendar({bool add = false}) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CalendarScreen(prefs: p, addOnOpen: add)));
    if (mounted) setState(() {});
  }

  /// يفتح المكان الذي تقصده المهمة. الورد بلا ختمة شخصية يفتح تبويب «الورد».
  Future<void> _openTask(TaskLink l) async {
    final pl = l.target == TaskTarget.wird ? personalPlan(p, today) : null;
    if (l.target == TaskTarget.wird && (pl == null || !pl.active)) return widget.onGoAccount();
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => switch (l.target) {
        TaskTarget.adhkar => AdhkarScreen(category: l.category!),
        TaskTarget.adhkarList => const AdhkarListScreen(),
        TaskTarget.wird =>
          ReaderScreen(from: pl!.from, to: pl.to, alreadyDone: pl.doneToday, onMarkDone: _markDone, prefs: p),
        TaskTarget.page => ReaderScreen(initialPage: l.page, prefs: p),
        TaskTarget.hadith => const HadithTopicsScreen(),
        TaskTarget.quiz => QuizScreen(prefs: p),
        TaskTarget.qibla => QiblaScreen(prefs: p),
      },
    ));
    if (mounted) setState(() {});
  }

  Widget _tasksCard() {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final wide = isWide(context);
    final doneN = _tasks.where((t) => t['d'] == true).length;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: _openGoals,
              child: Row(children: [
                Icon(Icons.flag_outlined, color: cs.primary),
                SizedBox(width: 8),
                Flexible(child: Text(tr('يومي وأهدافي'), style: tt.titleMedium)),
                Icon(Icons.chevron_right, size: 20, color: cs.onSurfaceVariant),
              ]),
            ),
          ),
          TextButton.icon(
            onPressed: () => _openCalendar(add: true),
            icon: Icon(Icons.edit_calendar_outlined, size: 18),
            label: Text(tr('موعد')),
          ),
          if (!wide)
            IconButton.filled(
              tooltip: tr('إضافة مهمة'),
              onPressed: _openAddSheet,
              icon: Icon(Icons.add),
            ),
        ]),
        if (wide) ...[
          SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                controller: taskC,
                maxLength: 80,
                onSubmitted: (_) => _addTask(),
                decoration: InputDecoration(hintText: tr('أضف مهمة'), counterText: ''),
              ),
            ),
            SizedBox(width: 8),
            IconButton.filled(
              tooltip: tr('إضافة'),
              onPressed: () => _addTask(),
              icon: Icon(Icons.add),
            ),
          ]),
        ],
        if (suggestionNow(p, _tasks, tr) case final s?) _suggestionRow(s),
        if (upcomingEvents(p).firstOrNull case final e?) ...[
          SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _openCalendar,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Icon(eventKindIcons['${e['k']}'] ?? Icons.event, size: 20, color: cs.onPrimaryContainer),
                SizedBox(width: 12),
                Expanded(
                  child: Text(trf('أقرب موعد: {0} · {1}', ['${e['t']}', daysUntilText('${e['date']}')]),
                      style: TextStyle(color: cs.onPrimaryContainer, fontWeight: FontWeight.w500)),
                ),
              ]),
            ),
          ),
          if (e['k'] == 'exam' && e['date'] == today)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(tr('يوم اختبار؟ اكتفِ اليوم بصفحة واحدة من وردك، فأحب الأعمال أدومها وإن قلّ.'),
                  style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
            ),
        ],
        AnimatedSize(
          duration: Duration(milliseconds: 220),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_tasks.isEmpty)
              Padding(
                padding: EdgeInsets.only(top: 16),
                child: Text(
                  wide ? tr('لا توجد مهام. أضف أول مهمة.') : tr('لا توجد مهام. اضغط + لإضافة أول مهمة.'),
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              ),
            if (_tasks.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(top: 16, bottom: 8),
                child: Row(children: [
                  TaskRing(total: _tasks.length, done: doneN),
                  SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        doneN >= _tasks.length
                            ? tr('أنجزت كل مهامك')
                            : tasksLeftText(_tasks.length - doneN),
                        style: tt.titleMedium?.copyWith(color: doneN >= _tasks.length ? cs.primary : cs.onSurface),
                      ),
                    ]),
                  ),
                ]),
              ),
            SizedBox(height: 4),
            for (final t in _tasks)
              _TaskRow(
                key: ValueKey(t['id']),
                text: '${t['t']}',
                due: t['due'] as String?,
                done: t['d'] == true,
                onToggle: (v) {
                  t['d'] = v;
                  v ? t['dd'] = today : t.remove('dd'); // يوم الإنجاز
                  _saveTasks();
                  if (v) showPraise(context);
                },
                onOpen: switch (taskLink('${t['t']}')) { final l? => () => _openTask(l), _ => null },
                onDelete: () => _removeTask(t),
              ),
            if (doneN > 0)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () {
                    _tasks.removeWhere((t) => t['d'] == true);
                    _saveTasks();
                  },
                  child: Text(tr('حذف المنجزة')),
                ),
              ),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(valueListenable: WebPush.state, builder: (context, _, __) => _page(context));
  }

  Widget _page(BuildContext context) {
    final wide = isWide(context);
    final hint = WebPushCard.showHint(p) ? 1 : 0;
    return Scaffold(
      body: PageColumn(
        maxWidth: 760,
        twoColumn: true,
        span: wide ? (WeeklySummaryCard.show ? 2 : 1) + hint : 0,
        children: wide
            ? [
                RafeeqBanner(prefs: p),
                if (WebPushCard.showHint(p)) WebPushCard(prefs: p, compact: true, onHidden: _refresh),
                if (WeeklySummaryCard.show) WeeklySummaryCard(prefs: p),
                // عمودان: «يومك» في الأول، والوقت والمواقيت والإلهام في الثاني
                ..._interleave([
                  _wirdCard(),
                  _tasksCard(),
                  Panel(child: ShortcutsRow(prefs: p, onReturn: _refresh)),
                ], [
                  TimeCard(prefs: p),
                  PrayerTimesCard(prefs: p),
                  InspirationCard(),
                ]),
              ]
            : [
                ThemeSwitchRow(),
                RafeeqBanner(prefs: p),
                if (WebPushCard.showHint(p)) WebPushCard(prefs: p, compact: true, onHidden: _refresh),
                _wirdCard(),
                _tasksCard(),
                TimeCard(prefs: p),
                PrayerTimesCard(prefs: p),
                if (WeeklySummaryCard.show) WeeklySummaryCard(prefs: p),
                InspirationCard(),
                YearHeatmap(prefs: p),
                ShortcutsRow(prefs: p, onReturn: _refresh),
              ],
        footer: [
          if (wide) YearHeatmap(prefs: p),
          _donateLine(),
        ],
      ),
    );
  }
}

/// «بقي … مهام» بصيغة العدد العربية الصحيحة.
String tasksLeftText(int n) {
  if (n == 1) return tr('بقيت مهمة واحدة');
  if (n == 2) return tr('بقيت مهمتان');
  if (n <= 10) return trf('بقي {0} مهام', [arNum(n)]);
  return trf('بقي {0} مهمة', [arNum(n)]);
}

/// البطاقة الرئيسية حسب وقت اليوم: أذكار الصباح، أذكار المساء،
/// سورة الكهف ليلة الجمعة ويومها، أذكار النوم والوتر ليلاً، ومواصلة القراءة ظهراً.
class TimeCard extends StatelessWidget {
  final SharedPreferences prefs;
  const TimeCard({super.key, required this.prefs});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final h = now.hour;
    final kahf = (now.weekday == DateTime.thursday && h >= 18) ||
        (now.weekday == DateTime.friday && h < 18);

    late final IconData icon;
    late final String title, sub, action;
    late final VoidCallback onTap;
    void openAdhkar(AdhkarCategory c) => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => AdhkarScreen(category: c),
        ));
    void openPage(int page) => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ReaderScreen(initialPage: page, prefs: prefs),
        ));

    if (kahf) {
      icon = Icons.auto_stories_outlined;
      title = tr('سورة الكهف');
      sub = now.weekday == DateTime.thursday
          ? tr('ليلة الجمعة: نوّر ما بين الجمعتين بقراءة سورة الكهف.')
          : tr('يوم الجمعة: نوّر ما بين الجمعتين بقراءة سورة الكهف.');
      action = tr('اقرأ الكهف');
      onTap = () => openPage(surahStartPage[17]);
    } else if (h >= 4 && h < 12) {
      icon = Icons.wb_sunny_outlined;
      title = tr('أذكار الصباح');
      sub = tr('ابدأ يومك بذكر الله، ففيها حفظ وطمأنينة');
      action = tr('ابدأ الأذكار');
      onTap = () => openAdhkar(morningAdhkar);
    } else if (h >= 15 && h < 21) {
      icon = Icons.nights_stay_outlined;
      title = tr('أذكار المساء');
      sub = tr('اختم نهارك بذكر الله');
      action = tr('ابدأ الأذكار');
      onTap = () => openAdhkar(eveningAdhkar);
    } else if (h >= 21 || h < 4) {
      icon = Icons.bedtime_outlined;
      title = tr('أذكار النوم والوتر');
      sub = tr('اجعل آخر يومك ذكراً، ولا تنسَ صلاة الوتر');
      action = tr('أذكار النوم');
      onTap = () => openAdhkar(sleepAdhkar);
    } else {
      final last = prefs.getInt('lastpage');
      icon = Icons.menu_book_outlined;
      title = tr('وقفة مع القرآن');
      sub = last != null
          ? trf('أكمل من حيث وقفت (صفحة {0})', [arNum(last)])
          : tr('اقرأ صفحة واحدة الآن، فالقليل الدائم خير');
      action = tr('اقرأ');
      onTap = () => openPage(last ?? 1);
    }

    return LiftTile(
      onTap: onTap,
      color: cs.secondaryContainer,
      padding: EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Row(children: [
        Icon(icon, color: cs.secondary, size: 28),
        SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: GoogleFonts.amiri(
                  fontSize: 22,
                  height: 1.4,
                  fontWeight: FontWeight.bold,
                  color: cs.onSecondaryContainer,
                )),
            SizedBox(height: 2),
            Text(sub, style: TextStyle(color: cs.onSecondaryContainer.withOpacity(0.8), fontSize: 15)),
          ]),
        ),
        SizedBox(width: 8),
        Row(mainAxisSize: MainAxisSize.min, children: [
          if (isWide(context)) Text(action, style: TextStyle(color: cs.secondary, fontWeight: FontWeight.w500)),
          Icon(Icons.chevron_right, color: cs.secondary, semanticLabel: action),
        ]),
      ]),
    );
  }
}

/// صف مهمة: لمس بزوايا دائرية، وتلاشي سلس عند التأشير أو الحذف.
class _TaskRow extends StatelessWidget {
  final String text;
  final String? due;
  final bool done;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  /// مهمة لها مكان في التطبيق: الضغط عليها يفتحه، والمربع يعلّمها منجزة.
  final VoidCallback? onOpen;
  const _TaskRow({
    super.key,
    required this.text,
    this.due,
    required this.done,
    required this.onToggle,
    required this.onDelete,
    this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(top: 8),
      child: Material(
        color: done ? cs.primaryContainer.withOpacity(0.45) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onOpen ?? () => onToggle(!done),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(children: [
              Checkbox(
                value: done,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                onChanged: (v) => onToggle(v == true),
              ),
              Expanded(
                child: AnimatedDefaultTextStyle(
                  duration: Duration(milliseconds: 200),
                  style: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 16,
                    color: done ? cs.onSurfaceVariant : cs.onSurface,
                    decoration: done ? TextDecoration.lineThrough : TextDecoration.none,
                  ),
                  child: due == null
                      ? Text(text)
                      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(text),
                          Text(
                            due == dateKey(DateTime.now())
                                ? tr('اليوم')
                                : due == addDays(dateKey(DateTime.now()), 1)
                                    ? tr('غداً')
                                    : longDate(due!),
                            style: TextStyle(fontSize: 13, color: cs.secondary, decoration: TextDecoration.none),
                          ),
                        ]),
                ),
              ),
              if (onOpen != null) Icon(Icons.chevron_right, size: 20, color: cs.primary, semanticLabel: tr('افتح')),
              IconButton(
                tooltip: tr('حذف'),
                icon: Icon(Icons.delete_outline),
                onPressed: onDelete,
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../appearance.dart';
import '../calendar.dart';
import '../goals.dart';

import '../data.dart';
import '../progress.dart';
import '../prayer.dart';
import '../responsive.dart';
import '../widgets.dart';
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
  const HomeScreen({super.key, required this.prefs, required this.onGoAccount});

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
    taskC.dispose();
    super.dispose();
  }

  Future<void> _saveTasks() async {
    await p.setString('tasks', jsonEncode(_tasks));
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
    final l = [...doneDays];
    if (!l.contains(today)) l.add(today);
    await p.setStringList('pw_done', l);
    await logPages(p, pages ?? (p.getInt('pw_ppd') ?? 1));
    if (mounted) setState(() {});
  }

  /// «يوم صعب»: صفحة واحدة فقط تحسب ورد اليوم حتى لا تنقطع السلسلة.
  Future<void> _hardDay(Plan pl) async {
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

  Widget _hardDayButton(Plan pl) => Align(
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
          Text(tr('وردك اليومي'), style: tt.titleMedium),
          SizedBox(height: 8),
          Text(tr('اختر عدد الصفحات التي تريد قراءتها كل يوم لنتابع تقدمك.')),
          SizedBox(height: 12),
          FilledButton(onPressed: widget.onGoAccount, child: Text(tr('حدد وردك'))),
          TextButton.icon(
            onPressed: _openGoals,
            icon: Icon(Icons.flag_outlined, size: 18),
            label: Text(tr('أهدافي')),
          ),
        ]),
      );
    }
    final start = p.getString('pw_start') ?? today;
    final pl = planFor({'startDate': start, 'pagesPerDay': ppd, 'totalPages': 604}, today);
    final done = doneDays.contains(today);
    final daysDone = doneDays.length;
    final pagesRead = (daysDone * ppd).clamp(0, 604);
    final frac = pagesRead / 604;
    final active = pl != null && pl.state == PlanState.active;
    final pct = (frac * 100).round();
    if (!isWide(context)) {
      return Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(tr('وردك اليوم'), style: tt.titleMedium)),
            IconButton(
              tooltip: tr('أهدافي'),
              onPressed: _openGoals,
              icon: Icon(Icons.flag_outlined),
            ),
            Icon(done ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 22, color: done ? cs.primary : cs.outline),
          ]),
          SizedBox(height: 6),
          Text(
            active ? trf('صفحة {0} إلى {1}', [arNum(pl.from), arNum(pl.to)]) : tr('لا يوجد ورد اليوم'),
            style: tt.titleLarge?.copyWith(color: cs.primary, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 14),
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
            Text(arNum(_streak()), style: TextStyle(fontWeight: FontWeight.bold)),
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
          ],
        ]),
      );
    }
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('تقدمك في وردك'), style: tt.titleMedium),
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
                    style: tt.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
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
                style: tt.titleMedium?.copyWith(color: cs.primary, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Row(children: [
                Icon(done ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 20, color: done ? cs.primary : cs.outline),
                SizedBox(width: 6),
                Text(done ? tr('أنهيت وردك اليوم') : tr('لم تنهِ ورد اليوم بعد')),
              ]),
              TextButton.icon(
                onPressed: _openGoals,
                icon: Icon(Icons.flag_outlined, size: 18),
                label: Text(tr('أهدافي')),
              ),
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
        ],
      ]),
    );
  }

  Widget _stat(IconData icon, String value, String label) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 16, horizontal: 6),
        decoration: BoxDecoration(
          color: cs.primaryContainer.withOpacity(0.6),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(children: [
          Icon(icon, size: 22, color: cs.primary),
          SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
        ]),
      ),
    );
  }

  Future<void> _donate() async {
    final ok = await launchUrl(Uri.parse('https://ehsan.sa/'), mode: LaunchMode.externalApplication);
    if (!ok && mounted) _snack(tr('تعذّر فتح منصة إحسان'));
  }

  Widget _donateCard() {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return LiftTile(
      onTap: _donate,
      child: Row(children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: cs.secondaryContainer,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(Icons.volunteer_activism_outlined, color: cs.secondary),
        ),
        SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('تبرّع عبر منصة إحسان'), style: tt.titleMedium),
            SizedBox(height: 2),
            Text(tr('المنصة الوطنية للعمل الخيري'),
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
          ]),
        ),
        SizedBox(width: 8),
        FilledButton(onPressed: _donate, child: Text(tr('تبرّع'))),
      ]),
    );
  }

  Future<void> _openGoals() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GoalsScreen(prefs: p)));
    if (mounted) setState(() {});
  }

  Future<void> _openCalendar() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CalendarScreen(prefs: p)));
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
          Expanded(child: Text(tr('المهام'), style: tt.titleMedium)),
          IconButton(
            tooltip: tr('التقويم'),
            onPressed: _openCalendar,
            icon: Icon(Icons.calendar_month_outlined),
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
        if (upcomingEvents(p).firstOrNull case final e?) ...[
          SizedBox(height: 10),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _openCalendar,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Icon(eventKindIcons['${e['k']}'] ?? Icons.event, size: 20, color: cs.onPrimaryContainer),
                SizedBox(width: 10),
                Expanded(
                  child: Text(trf('أقرب موعد: {0} · {1}', ['${e['t']}', daysUntilText('${e['date']}')]),
                      style: TextStyle(color: cs.onPrimaryContainer, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          ),
          if (e['k'] == 'exam' && e['date'] == today)
            Padding(
              padding: EdgeInsets.only(top: 6),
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
                      Text(trf('{0} من {1}', [arNum(doneN), arNum(_tasks.length)]),
                          style: tt.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      SizedBox(height: 4),
                      Text(
                        doneN >= _tasks.length
                            ? tr('أحسنت! أنجزت كل مهامك')
                            : tasksLeftText(_tasks.length - doneN),
                        style: TextStyle(color: doneN >= _tasks.length ? cs.primary : cs.onSurfaceVariant),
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
                  _saveTasks();
                },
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
    final wide = isWide(context);
    return Scaffold(
      body: PageColumn(
        maxWidth: 760,
        twoColumn: true,
        span: wide ? (WeeklySummaryCard.show ? 4 : 3) : 0,
        children: [
          if (!wide) ThemeSwitchRow(),
          RafeeqBanner(prefs: p),
          TimeCard(prefs: p),
          PrayerTimesCard(prefs: p),
          if (WeeklySummaryCard.show) WeeklySummaryCard(prefs: p),
          _tasksCard(),
          _wirdCard(),
          AyahOfDayCard(),
          HadithOfDayCard(),
          YearHeatmap(prefs: p),
        ],
        footer: [
          AdhkarTopics(),
          _donateCard(),
          MottoCard(),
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
      sub = tr('ابدأ يومك بذكر الله، ففيها حفظ وطمأنينة.');
      action = tr('ابدأ الأذكار');
      onTap = () => openAdhkar(morningAdhkar);
    } else if (h >= 15 && h < 21) {
      icon = Icons.nights_stay_outlined;
      title = tr('أذكار المساء');
      sub = tr('اختم نهارك بذكر الله.');
      action = tr('ابدأ الأذكار');
      onTap = () => openAdhkar(eveningAdhkar);
    } else if (h >= 21 || h < 4) {
      icon = Icons.bedtime_outlined;
      title = tr('أذكار النوم والوتر');
      sub = tr('اجعل آخر يومك ذكراً، ولا تنسَ صلاة الوتر.');
      action = tr('أذكار النوم');
      onTap = () => openAdhkar(sleepAdhkar);
    } else {
      final last = prefs.getInt('lastpage');
      icon = Icons.menu_book_outlined;
      title = tr('وقفة مع القرآن');
      sub = last != null
          ? trf('أكمل من حيث وقفت (صفحة {0})', [arNum(last)])
          : tr('اقرأ صفحة واحدة الآن، فالقليل الدائم خير.');
      action = tr('اقرأ');
      onTap = () => openPage(last ?? 1);
    }

    return LiftTile(
      onTap: onTap,
      color: cs.secondaryContainer,
      padding: EdgeInsets.symmetric(horizontal: 22, vertical: 22),
      child: Row(children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: cardColor(context).withOpacity(0.7),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: cs.secondary, size: 26),
        ),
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
            Text(sub, style: TextStyle(color: cs.onSecondaryContainer.withOpacity(0.8), fontSize: 14)),
          ]),
        ),
        SizedBox(width: 8),
        Row(mainAxisSize: MainAxisSize.min, children: [
          if (isWide(context)) Text(action, style: TextStyle(color: cs.secondary, fontWeight: FontWeight.w700)),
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
  const _TaskRow({
    super.key,
    required this.text,
    this.due,
    required this.done,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(top: 6),
      child: Material(
        color: done ? cs.primaryContainer.withOpacity(0.45) : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => onToggle(!done),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(children: [
              Checkbox(
                value: done,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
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
                            style: TextStyle(fontSize: 12, color: cs.secondary, decoration: TextDecoration.none),
                          ),
                        ]),
                ),
              ),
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

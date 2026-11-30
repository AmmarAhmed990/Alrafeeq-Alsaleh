import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../appearance.dart';
import '../config.dart';
import '../data.dart';
import '../responsive.dart';
import '../widgets.dart';
import 'reader_screen.dart';

typedef Json = Map<String, dynamic>;

class GroupScreen extends StatefulWidget {
  final String code;
  final SharedPreferences prefs;
  final VoidCallback onLeave;
  const GroupScreen({
    super.key,
    required this.code,
    required this.prefs,
    required this.onLeave,
  });

  @override
  State<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends State<GroupScreen> with WidgetsBindingObserver {
  final sb = Supabase.instance.client;
  late final String uid = sb.auth.currentUser!.id;
  RealtimeChannel? channel;
  Timer? dayTimer, pollTimer, debounce, kickTimer;

  Json? group; // الصف الكامل (للأعضاء والمضيف)
  Json? preview; // معاينة (لمن معه الرمز فقط)
  bool loaded = false, loading = false, reloadAgain = false, joining = false;
  String? err;
  List<Json> members = [], requests = [], nudges = [];
  Json? allowed;
  String today = dateKey(DateTime.now());
  String? kickConfirm;
  int tab = 0;

  // إعدادات المضيف
  final setNameC = TextEditingController();
  final setPpdC = TextEditingController();
  String setStart = dateKey(DateTime.now());
  bool settingsInit = false;
  final joinNameC = TextEditingController();

  Json? get info => group ?? preview;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    joinNameC.text = widget.prefs.getString('name') ?? '';

    final ch = sb.channel('g-${widget.code}');
    void watch(String table, String column) {
      ch.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: column,
          value: widget.code,
        ),
        callback: (_) => _scheduleLoad(),
      );
    }

    watch('groups', 'code');
    for (final t in ['members', 'completions', 'requests', 'allowed', 'nudges']) {
      watch(t, 'group_code');
    }
    ch.subscribe();
    channel = ch;

    _load();
    // احتياط: تحديث دوري إذا انقطع البث المباشر
    pollTimer = Timer.periodic(const Duration(seconds: 20), (_) => _load());
    dayTimer = Timer.periodic(const Duration(seconds: 30), (_) => _checkDay());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (channel != null) sb.removeChannel(channel!);
    dayTimer?.cancel();
    pollTimer?.cancel();
    debounce?.cancel();
    kickTimer?.cancel();
    setNameC.dispose();
    setPpdC.dispose();
    joinNameC.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkDay();
      _load();
    }
  }

  void _checkDay() {
    final k = dateKey(DateTime.now());
    if (k != today && mounted) {
      setState(() => today = k);
      _load();
    }
  }

  void _scheduleLoad() {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 250), _load);
  }

  // ---------- تحميل البيانات ----------
  Json _groupJson(Map<String, dynamic> g) => {
        'name': g['name'],
        'pagesPerDay': g['pages_per_day'],
        'startDate': g['start_date'],
        'totalPages': g['total_pages'] ?? 604,
        'ownerUid': g['owner_id'],
      };

  int _ms(dynamic v) =>
      v is String ? (DateTime.tryParse(v)?.millisecondsSinceEpoch ?? 0) : 0;

  Future<void> _load() async {
    if (!mounted) return;
    if (loading) {
      reloadAgain = true;
      return;
    }
    loading = true;
    try {
      final g = await sb.from('groups').select().eq('code', widget.code).maybeSingle();
      Json? full;
      Json? prev;
      if (g != null) {
        full = _groupJson(g);
      } else {
        final r = await sb.rpc('group_preview', params: {'gcode': widget.code});
        if (r is List && r.isNotEmpty) {
          final p = Map<String, dynamic>.from(r.first as Map);
          prev = {
            'name': p['name'],
            'pagesPerDay': p['pages_per_day'],
            'startDate': p['start_date'],
            'totalPages': 604,
            'ownerUid': null,
          };
        }
      }

      final mem = List<Map<String, dynamic>>.from(
          await sb.from('members').select().eq('group_code', widget.code));
      final comps = List<Map<String, dynamic>>.from(
          await sb.from('completions').select().eq('group_code', widget.code));
      final reqs = List<Map<String, dynamic>>.from(
          await sb.from('requests').select().eq('group_code', widget.code));
      final alw = List<Map<String, dynamic>>.from(
          await sb.from('allowed').select().eq('group_code', widget.code));
      final nds = List<Map<String, dynamic>>.from(await sb
          .from('nudges')
          .select()
          .eq('group_code', widget.code)
          .eq('day', today));

      final done = <String, Map<String, bool>>{};
      for (final c in comps) {
        (done[c['user_id'] as String] ??= <String, bool>{})[c['day'] as String] = true;
      }
      Json? mine;
      for (final a in alw) {
        if (a['user_id'] == uid) mine = {'name': a['name']};
      }

      if (!mounted) return;
      setState(() {
        group = full;
        preview = prev;
        members = [
          for (final m in mem)
            {
              'id': m['user_id'],
              'name': m['name'],
              'joinedAt': _ms(m['joined_at']),
              'done': done[m['user_id']] ?? <String, bool>{},
            }
        ];
        requests = [
          for (final r in reqs)
            {'id': r['user_id'], 'name': r['name'], 'at': _ms(r['created_at'])}
        ];
        allowed = mine;
        nudges = [
          for (final n in nds) {'from': n['from_id'], 'to': n['to_id']}
        ];
        err = null;
        loaded = true;
        if (full != null && !settingsInit) {
          settingsInit = true;
          setNameC.text = (full['name'] as String?) ?? '';
          setPpdC.text = '${full['pagesPerDay'] ?? 4}';
          setStart = (full['startDate'] as String?) ?? dateKey(DateTime.now());
        }
      });
      _maybeAutoJoin();
    } catch (e) {
      if (mounted) {
        setState(() {
          err = 'تعذر تحميل البيانات. تأكد من الاتصال بالإنترنت.';
          loaded = true;
        });
      }
    } finally {
      loading = false;
      if (reloadAgain) {
        reloadAgain = false;
        _scheduleLoad();
      }
    }
  }

  // ---------- مساعدات ----------
  Json? get me {
    for (final m in members) {
      if (m['id'] == uid) return m;
    }
    return null;
  }

  Json? get myRequest {
    for (final r in requests) {
      if (r['id'] == uid) return r;
    }
    return null;
  }

  bool get isOwner => group != null && group!['ownerUid'] == uid;

  bool doneOn(Json? m, String k) {
    final d = m?['done'];
    return d is Map && d[k] == true;
  }

  String nameOf(String id) {
    for (final m in members) {
      if (m['id'] == id) return (m['name'] as String?) ?? 'أحد الأعضاء';
    }
    return 'أحد الأعضاء';
  }

  int completedDays(Json m, Plan p) {
    final d = m['done'];
    if (d is! Map) return 0;
    final startDate = info!['startDate'] as String;
    final last = p.idx < p.days - 1 ? p.idx : p.days - 1;
    var n = 0;
    d.forEach((k, v) {
      if (v == true && k is String) {
        final diff = dayDiff(startDate, k);
        if (diff >= 0 && diff <= last) n++;
      }
    });
    return n;
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  // ---------- العمليات ----------
  void _maybeAutoJoin() {
    if (joining || group == null && allowed == null || !loaded || me != null) return;
    if (allowed == null && !isOwner) return;
    joining = true;
    final name = (allowed?['name'] as String?) ?? widget.prefs.getString('name') ?? 'المضيف';
    sb.from('members').insert({
      'group_code': widget.code,
      'user_id': uid,
      'name': name,
    }).then((_) {
      joining = false;
      _load();
    }).catchError((_) {
      joining = false;
    });
  }

  Future<void> _toggleDone() async {
    final mine = me;
    if (mine == null) return;
    final next = !doneOn(mine, today);
    // تحديث فوري على الشاشة
    setState(() {
      final d = Map<String, bool>.from((mine['done'] as Map).cast<String, bool>());
      if (next) {
        d[today] = true;
      } else {
        d.remove(today);
      }
      mine['done'] = d;
    });
    try {
      if (next) {
        await sb.from('completions').upsert(
          {'group_code': widget.code, 'user_id': uid, 'day': today},
          onConflict: 'group_code,user_id,day',
          ignoreDuplicates: true,
        );
        _snack('تقبل الله، تم تسجيل وردك');
      } else {
        await sb
            .from('completions')
            .delete()
            .eq('group_code', widget.code)
            .eq('user_id', uid)
            .eq('day', today);
      }
    } catch (_) {
      _snack('ما انحفظ. جرّب مرة ثانية.');
    }
    _load();
  }

  Future<void> _nudge(Json m) async {
    try {
      await sb.from('nudges').upsert(
        {'group_code': widget.code, 'from_id': uid, 'to_id': m['id'], 'day': today},
        onConflict: 'group_code,from_id,to_id,day',
        ignoreDuplicates: true,
      );
      _snack('أرسلت تذكير ل${m['name'] ?? 'العضو'}');
      _load();
    } catch (_) {
      _snack('ما انرسل التذكير');
    }
  }

  Future<void> _requestJoin() async {
    final name = clip(joinNameC.text.trim(), 24);
    if (name.isEmpty) {
      _snack('اكتب اسمك');
      return;
    }
    try {
      await sb.from('requests').upsert(
        {'group_code': widget.code, 'user_id': uid, 'name': name},
        onConflict: 'group_code,user_id',
      );
      await widget.prefs.setString('name', name);
      _snack('أرسلنا طلبك للمضيف');
      _load();
    } catch (_) {
      _snack('ما انرسل الطلب. جرّب مرة ثانية.');
    }
  }

  Future<void> _cancelRequest() async {
    try {
      await sb.from('requests').delete().eq('group_code', widget.code).eq('user_id', uid);
      _load();
    } catch (_) {
      _snack('ما انلغى الطلب');
    }
  }

  Future<void> _approve(Json r) async {
    try {
      await sb.from('allowed').upsert(
        {'group_code': widget.code, 'user_id': r['id'], 'name': r['name'] ?? 'عضو'},
        onConflict: 'group_code,user_id',
      );
      await sb
          .from('requests')
          .delete()
          .eq('group_code', widget.code)
          .eq('user_id', r['id'] as String);
      _snack('تمت الموافقة على ${r['name'] ?? 'العضو'}');
      _load();
    } catch (_) {
      _snack('ما قدرنا نوافق. جرّب مرة ثانية.');
    }
  }

  Future<void> _decline(Json r) async {
    try {
      await sb
          .from('requests')
          .delete()
          .eq('group_code', widget.code)
          .eq('user_id', r['id'] as String);
      _load();
    } catch (_) {
      _snack('ما قدرنا نرفض الطلب');
    }
  }

  Future<void> _removeMember(Json m) async {
    final id = m['id'] as String;
    if (kickConfirm != id) {
      setState(() => kickConfirm = id);
      kickTimer?.cancel();
      kickTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => kickConfirm = null);
      });
      return;
    }
    kickTimer?.cancel();
    setState(() => kickConfirm = null);
    try {
      // نحذف الموافقة أولاً حتى لا يرجع تلقائياً
      await sb.from('allowed').delete().eq('group_code', widget.code).eq('user_id', id);
      await sb.from('members').delete().eq('group_code', widget.code).eq('user_id', id);
      await sb.from('completions').delete().eq('group_code', widget.code).eq('user_id', id);
      _snack('تمت إزالة ${m['name'] ?? 'العضو'}');
      _load();
    } catch (_) {
      _snack('ما قدرنا نزيله. جرّب مرة ثانية.');
    }
  }

  Future<void> _saveSettings() async {
    final v = int.tryParse(setPpdC.text.trim());
    if (v == null || v < 1 || v > 604) {
      _snack('اكتب عدد صفحات صحيح بين ١ و ٦٠٤');
      return;
    }
    final n = clip(setNameC.text.trim(), 40);
    try {
      await sb.from('groups').update({
        'name': n.isEmpty ? 'ختمة القروب' : n,
        'pages_per_day': v,
        'start_date': setStart,
      }).eq('code', widget.code);
      _snack('تم الحفظ');
      _load();
    } catch (_) {
      _snack('ما قدرنا نحفظ الإعدادات');
    }
  }

  Future<void> _pickStart() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: parseKey(setStart),
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 2)),
    );
    if (d != null) setState(() => setStart = dateKey(d));
  }

  String get _inviteText {
    final b = StringBuffer(
        'انضم لختمتنا «${info?['name'] ?? 'ختمة القروب'}» على تطبيق الرفيق الصالح.\nالرمز: ${widget.code}');
    if (webUrl.isNotEmpty) b.write('\nأو افتح: $webUrl/?g=${widget.code}');
    return b.toString();
  }

  Future<void> _shareWhatsApp() async {
    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(_inviteText)}');
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) _snack('ما انفتح واتساب. انسخ الدعوة وأرسلها يدوياً.');
    } catch (_) {
      _snack('ما انفتح واتساب. انسخ الدعوة وأرسلها يدوياً.');
    }
  }

  Future<void> _copyInvite() async {
    await Clipboard.setData(ClipboardData(text: _inviteText));
    _snack('نُسخت الدعوة');
  }

  // ---------- الواجهة ----------
  int _pendingCount() {
    if (!isOwner) return 0;
    return requests.where((r) => !members.any((m) => m['id'] == r['id'])).length;
  }

  int _streak(Json m) {
    final start = info!['startDate'] as String;
    var k = doneOn(m, today) ? today : addDays(today, -1);
    var n = 0;
    while (dayDiff(start, k) >= 0 && doneOn(m, k)) {
      n++;
      k = addDays(k, -1);
    }
    return n;
  }

  void _openReader(Plan p, bool done) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ReaderScreen(
        from: p.from,
        to: p.to,
        alreadyDone: done,
        onMarkDone: _toggleDone,
        prefs: widget.prefs,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final pending = _pendingCount();
    final parts = <Widget>[
      SegmentedButton<int>(
        showSelectedIcon: false,
        segments: [
          const ButtonSegment(value: 0, label: Text('اليوم'), icon: Icon(Icons.today)),
          ButtonSegment(
            value: 1,
            label: Text(pending > 0 ? 'القروب (${arNum(pending)})' : 'القروب'),
            icon: const Icon(Icons.groups),
          ),
        ],
        selected: {tab},
        onSelectionChanged: (v) => setState(() => tab = v.first),
      ),
    ];

    if (tab == 0) {
      if (err != null) parts.add(BannerBox(err!));
      parts.add(_hero());
      final nb = _nudgeBanner();
      if (nb != null) parts.add(nb);
      final jb = _joinCard();
      if (jb != null) parts.add(jb);
      parts.add(const MottoCard());
    } else {
      if (me != null || isOwner) parts.add(_shareCard());
      final hb = _hostCard();
      if (hb != null) parts.add(hb);
      if (info != null && members.isNotEmpty) parts.add(_roster());
      if (isOwner) parts.add(_settingsCard());
      parts.add(Center(
        child: TextButton(
          onPressed: widget.onLeave,
          child: const Text('الخروج من هذا القروب على هذا الجهاز'),
        ),
      ));
    }

    return Scaffold(
      appBar: isWide(context)
          ? null
          : AppBar(
              title: Text((info?['name'] as String?) ?? 'الرفيق الصالح'),
              actions: const [ThemeSwitch(), SizedBox(width: 12)],
            ),
      body: PageColumn(children: [
        if (isWide(context))
          Text((info?['name'] as String?) ?? 'الرفيق الصالح',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        ...parts,
      ]),
    );
  }

  TextStyle? _subStyle(BuildContext c) => Theme.of(c).textTheme.bodyMedium?.copyWith(
        color: Theme.of(c).colorScheme.onSurfaceVariant,
      );

  Widget _hero() {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final sub = _subStyle(context);

    if (!loaded) {
      return const Panel(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Center(child: LoadingView(size: 56, message: 'نحمّل الختمة')),
        ),
      );
    }
    if (info == null) {
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('ما لقينا هذا القروب', style: tt.titleMedium),
            const SizedBox(height: 8),
            Text('تأكد من الرمز، أو ابدأ ختمة جديدة.', style: sub),
            const SizedBox(height: 12),
            FilledButton(onPressed: widget.onLeave, child: const Text('الرجوع للبداية')),
          ],
        ),
      );
    }
    final p = planFor(info, today);
    if (p == null) return Panel(child: Text('إعدادات الختمة ناقصة.', style: sub));

    if (p.state == PlanState.before) {
      return Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(longDate(today), style: sub),
          const SizedBox(height: 8),
          Text('تبدأ الختمة', style: sub),
          Text(longDate(info!['startDate'] as String),
              style: tt.headlineMedium?.copyWith(color: cs.primary, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('الورد اليومي ${arNum(p.ppd)} ${pagesWord(p.ppd)}', style: sub),
        ]),
      );
    }
    if (p.state == PlanState.finished) {
      return Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('اكتملت الختمة', style: tt.titleMedium),
          const SizedBox(height: 8),
          Text('تقبل الله منا ومنكم',
              style: tt.headlineMedium?.copyWith(color: cs.primary, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('خلصتوا ${arNum(p.total)} صفحة خلال ${arNum(p.days)} يوم.', style: sub),
        ]),
      );
    }

    final n = p.to - p.from + 1;
    final mine = me;
    final done = doneOn(mine, today);
    final finished = members.where((m) => doneOn(m, today)).length;
    final count = members.length;
    final rangeText = p.from == p.to ? arNum(p.from) : '${arNum(p.from)} – ${arNum(p.to)}';
    final streakN = mine != null ? _streak(mine) : 0;

    Widget action;
    if (mine == null) {
      action = Text(
        myRequest != null
            ? 'طلبك وصل للمضيف. انتظر الموافقة.'
            : 'اطلب الانضمام من الأسفل، والمضيف يوافق عليك.',
        style: sub,
      );
    } else {
      action = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FilledButton.icon(
          onPressed: () => _openReader(p, done),
          icon: const Icon(Icons.menu_book),
          label: const Text('اقرأ وردك'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            textStyle: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 10),
        if (done)
          FilledButton.tonalIcon(
            onPressed: _toggleDone,
            icon: const Icon(Icons.check_circle),
            label: const Text('أنهيت ورد اليوم · اضغط للتراجع'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          )
        else
          OutlinedButton.icon(
            onPressed: _toggleDone,
            icon: const Icon(Icons.check),
            label: const Text('أنهيت وردي'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
      ]);
    }

    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('ورد اليوم · ${longDate(today)}', style: sub),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(rangeText,
                style: tt.displayMedium?.copyWith(color: cs.primary, fontWeight: FontWeight.bold)),
            const SizedBox(width: 8),
            Text(p.from == p.to ? 'صفحة' : 'صفحات',
                style: tt.titleMedium?.copyWith(color: cs.onSurfaceVariant)),
          ],
        ),
        Text('اليوم ${arNum(p.idx + 1)} من ${arNum(p.days)} · ${arNum(n)} ${pagesWord(n)}',
            style: sub),
        if (streakN > 0) ...[
          const SizedBox(height: 8),
          Row(children: [
            Icon(Icons.local_fire_department, size: 20, color: cs.primary),
            const SizedBox(width: 4),
            Text('${arNum(streakN)} ${streakN == 1 ? 'يوم' : 'أيام'} متتالية',
                style: TextStyle(color: cs.primary, fontWeight: FontWeight.w600)),
          ]),
        ],
        const SizedBox(height: 16),
        action,
        if (count > 0) ...[
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('أنهوا ورد اليوم', style: sub),
            Text('${arNum(finished)} من ${arNum(count)}', style: sub),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(value: finished / count, minHeight: 8),
          ),
        ],
      ]),
    );
  }

  Widget? _nudgeBanner() {
    final mine = me;
    final p = planFor(info, today);
    if (mine == null || p == null || p.state != PlanState.active || doneOn(mine, today)) {
      return null;
    }
    final seen = <String>{};
    final names = <String>[];
    for (final x in nudges) {
      if (x['to'] == uid && x['from'] != uid && seen.add(x['from'] as String)) {
        names.add(nameOf(x['from'] as String));
      }
    }
    if (names.isEmpty) return null;
    return BannerBox('${names.join('، ')} ${names.length > 1 ? 'يذكرونك' : 'يذكرك'}: يلا ورد اليوم');
  }

  Widget? _joinCard() {
    final p = planFor(info, today);
    if (info == null || !loaded || me != null || isOwner) return null;
    if (p != null && p.state == PlanState.finished) return null;
    final tt = Theme.of(context).textTheme;
    final sub = _subStyle(context);

    if (allowed != null) {
      return Panel(child: Text('تمت الموافقة، جاري انضمامك…', style: sub));
    }
    if (myRequest != null) {
      return Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('بانتظار موافقة المضيف', style: tt.titleMedium),
          const SizedBox(height: 8),
          Text('وصل طلبك. أول ما يوافق عليك تدخل القروب مباشرة.', style: sub),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _cancelRequest, child: const Text('إلغاء الطلب')),
        ]),
      );
    }
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('انضم للختمة', style: tt.titleMedium),
        const SizedBox(height: 4),
        Text('المضيف يوافق على كل عضو جديد.', style: sub),
        const SizedBox(height: 14),
        TextField(
          controller: joinNameC,
          maxLength: 24,
          decoration: const InputDecoration(
            labelText: 'الاسم اللي يظهر لأصحابك',
            counterText: '',
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _requestJoin,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          child: const Text('اطلب الانضمام'),
        ),
      ]),
    );
  }

  Widget _shareCard() {
    final tt = Theme.of(context).textTheme;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('ادعُ أصحابك', style: tt.titleMedium),
        const SizedBox(height: 4),
        Text('اللي يكتب الرمز أو يفتح الرابط يرسل طلب انضمام، والمضيف يوافق عليه.',
            style: _subStyle(context)),
        const SizedBox(height: 10),
        Directionality(
          textDirection: TextDirection.ltr,
          child: SelectableText('الرمز: ${widget.code}', style: tt.titleMedium),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: _shareWhatsApp,
              icon: const Icon(Icons.send),
              label: const Text('واتساب'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _copyInvite,
              icon: const Icon(Icons.copy),
              label: const Text('نسخ الدعوة'),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget? _hostCard() {
    if (!isOwner) return null;
    final reqs = requests.where((r) => !members.any((m) => m['id'] == r['id'])).toList()
      ..sort((a, b) => ((a['at'] as num?) ?? 0).compareTo((b['at'] as num?) ?? 0));
    if (reqs.isEmpty) return null;
    final tt = Theme.of(context).textTheme;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('طلبات الانضمام', style: tt.titleMedium),
          Text(arNum(reqs.length), style: _subStyle(context)),
        ]),
        const SizedBox(height: 8),
        for (final r in reqs)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Expanded(
                child: Text((r['name'] as String?) ?? 'عضو جديد',
                    style: tt.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
              ),
              FilledButton(onPressed: () => _approve(r), child: const Text('قبول')),
              const SizedBox(width: 6),
              TextButton(onPressed: () => _decline(r), child: const Text('رفض')),
            ]),
          ),
      ]),
    );
  }

  List<String> _dotStates(Json m) {
    final start = info!['startDate'] as String;
    final out = <String>[];
    for (var i = 6; i >= 0; i--) {
      final k = addDays(today, -i);
      if (dayDiff(start, k) < 0) {
        out.add('na');
      } else if (doneOn(m, k)) {
        out.add('on');
      } else {
        out.add(i == 0 ? 'now' : 'miss');
      }
    }
    return out;
  }

  Widget _roster() {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final sub = _subStyle(context);
    final p = planFor(info, today);

    final active = p != null && p.state == PlanState.active;
    final owner = isOwner;
    final isMember = me != null;
    final ownerId = group?['ownerUid'];
    final sorted = [...members]
      ..sort((a, b) => ((a['joinedAt'] as num?) ?? 0).compareTo((b['joinedAt'] as num?) ?? 0));

    final rows = <Widget>[];
    for (final m in sorted) {
      final id = m['id'] as String;
      final isMe = id == uid;
      final isHost = id == ownerId;
      final done = active && doneOn(m, today);
      final name = (m['name'] as String?) ?? 'عضو';
      final initial = name.isEmpty ? '؟' : String.fromCharCode(name.runes.first);

      final actions = <Widget>[];
      if (active) {
        if (done) {
          actions.add(Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.check_circle, size: 20, color: cs.primary),
            const SizedBox(width: 4),
            Text('أنهى', style: TextStyle(color: cs.primary, fontWeight: FontWeight.w600)),
          ]));
        } else if (isMe) {
          actions.add(Text('ما أنهيت', style: sub));
        } else if (isMember) {
          final sent = nudges.any((x) => x['from'] == uid && x['to'] == id);
          actions.add(OutlinedButton(
            onPressed: sent ? null : () => _nudge(m),
            child: Text(sent ? 'تم التذكير' : 'ذكّره'),
          ));
        }
      }
      if (owner && !isMe) {
        final armed = kickConfirm == id;
        actions.add(TextButton(
          onPressed: () => _removeMember(m),
          style: TextButton.styleFrom(foregroundColor: armed ? cs.error : cs.onSurfaceVariant),
          child: Text(armed ? 'تأكيد الإزالة' : 'إزالة'),
        ));
      }

      final cd = p != null && p.state != PlanState.before ? completedDays(m, p) : 0;
      rows.add(Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          CircleAvatar(
            backgroundColor: done ? cs.primary : cs.primaryContainer,
            foregroundColor: done ? cs.onPrimary : cs.onPrimaryContainer,
            child: Text(initial),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: name, style: tt.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                if (isMe) TextSpan(text: '  (أنت)', style: sub),
                if (isHost) TextSpan(text: '  المضيف', style: sub),
              ])),
              if (p != null && p.state != PlanState.before) ...[
                const SizedBox(height: 4),
                Row(children: [
                  DotsRow(_dotStates(m)),
                  const SizedBox(width: 10),
                  Text('${arNum(cd)} ${cd == 1 ? 'يوم' : 'أيام'}', style: sub),
                ]),
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: (cd / p.days).clamp(0.0, 1.0),
                        minHeight: 8,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('${arNum((cd * 100 / p.days).round())}٪', style: sub),
                ]),
              ],
            ]),
          ),
          if (actions.isNotEmpty)
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: actions),
        ]),
      ));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('الأعضاء', style: tt.titleSmall),
          Text(arNum(members.length), style: sub),
        ]),
      ),
      const SizedBox(height: 8),
      SoftCard(
        child: Column(children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            rows[i],
          ],
        ]),
      ),
    ]);
  }

  Widget _settingsCard() {
    final days = () {
      final v = int.tryParse(setPpdC.text.trim());
      if (v == null || v < 1 || v > 604) return '';
      return 'تخلص الختمة في ${arNum((604 / v).ceil())} يوم';
    }();
    return SoftCard(
        child: ExpansionTile(
        title: const Text('إعدادات الختمة (للمضيف)'),
        shape: const Border(),
        collapsedShape: const Border(),
        childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          TextField(
            controller: setNameC,
            maxLength: 40,
            decoration: const InputDecoration(
              labelText: 'اسم القروب',
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: setPpdC,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'الصفحات في اليوم',
            ),
          ),
          if (days.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(days, style: _subStyle(context)),
              ),
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickStart,
            icon: const Icon(Icons.event),
            label: Text('تاريخ البداية: ${longDate(setStart)}'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saveSettings,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            child: const Text('حفظ الإعدادات'),
          ),
        ],
      ),
    );
  }
}

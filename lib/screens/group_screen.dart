import '../shimmer.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../appearance.dart';
import '../config.dart';
import '../data.dart';
import '../my_groups.dart';
import '../progress.dart';
import '../responsive.dart';
import '../splash_bridge_stub.dart' if (dart.library.js_interop) '../splash_bridge_web.dart';
import '../widgets.dart';
import 'reader_screen.dart';
import '../i18n.dart';
import 'sign_in_screen.dart';

typedef Json = Map<String, dynamic>;

class GroupScreen extends StatefulWidget {
  final String code;
  final SharedPreferences prefs;
  final VoidCallback onLeave;
  final Widget? switcher; // التبديل بين مجموعات المستخدم
  const GroupScreen({
    super.key,
    required this.code,
    required this.prefs,
    required this.onLeave,
    this.switcher,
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
  bool setPublic = false;
  bool get isPublic => info?['isPublic'] == true;
  final joinNameC = TextEditingController();

  Json? get info => group ?? preview;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    joinNameC.text = widget.prefs.getString('name') ?? '';

    // قناة خاصة بالمجموعة: قاعدة البيانات تبث إشارة «تغيّر شيء» فقط،
    // ولا يستمع لها إلا الأعضاء والمضيف وأصحاب الطلبات (سياسة realtime.messages).
    final ch = sb.channel(
      'group:${widget.code}',
      opts: const RealtimeChannelConfig(private: true),
    );
    ch.onBroadcast(event: 'change', callback: (_) => _scheduleLoad());
    ch.subscribe();
    channel = ch;

    _showCache();
    _load();
    // احتياط: تحديث دوري إذا انقطع البث المباشر
    pollTimer = Timer.periodic(Duration(seconds: 20), (_) => _load());
    dayTimer = Timer.periodic(Duration(seconds: 30), (_) => _checkDay());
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
    debounce = Timer(Duration(milliseconds: 250), _load);
  }

  // ---------- تحميل البيانات ----------
  Json _groupJson(Map<String, dynamic> g) => {
        'name': g['name'],
        'pagesPerDay': g['pages_per_day'],
        'startDate': g['start_date'],
        'totalPages': g['total_pages'] ?? 604,
        'ownerUid': g['owner_id'],
        'isPublic': g['is_public'] == true,
      };

  int _ms(dynamic v) =>
      v is String ? (DateTime.tryParse(v)?.millisecondsSinceEpoch ?? 0) : 0;

  /// الخادم يرجع ١٠٠٠ صف كحد أقصى في الطلب، والمجموعة القديمة قد تتجاوزها.
  Future<List<Map<String, dynamic>>> _completions() async {
    final all = <Map<String, dynamic>>[];
    while (true) {
      final page = await sb
          .from('completions')
          .select('user_id,day')
          .eq('group_code', widget.code)
          .order('day', ascending: false)
          .order('user_id')
          .range(all.length, all.length + 999);
      all.addAll(page);
      if (page.length < 1000) return all;
    }
  }

  String get _cacheKey => '$groupCachePrefix${widget.code}';
  String _cached = '';

  /// آخر نسخة محفوظة على الجهاز تظهر فوراً، ثم يستبدلها رد الخادم.
  void _showCache() {
    try {
      _cached = widget.prefs.getString(_cacheKey) ?? '';
      if (_cached.isEmpty) return;
      final c = jsonDecode(_cached) as Map<String, dynamic>;
      if (c['uid'] != uid) return;
      final list = [
        for (final m in c['members'] as List)
          <String, dynamic>{
            'id': m['id'],
            'name': m['name'],
            'joinedAt': m['joinedAt'],
            'done': <String, bool>{for (final d in m['done'] as List) '$d': true},
          }
      ];
      group = Map<String, dynamic>.from(c['group'] as Map);
      members = list;
      loaded = true;
    } catch (_) {}
  }

  void _saveCache() {
    if (group == null || me == null) {
      if (_cached.isNotEmpty) widget.prefs.remove(_cacheKey);
      _cached = '';
      return;
    }
    final s = jsonEncode({
      'uid': uid,
      'group': group,
      'members': [
        for (final m in members)
          {'id': m['id'], 'name': m['name'], 'joinedAt': m['joinedAt'], 'done': (m['done'] as Map).keys.toList()}
      ],
    });
    if (s == _cached) return;
    _cached = s;
    widget.prefs.setString(_cacheKey, s);
  }

  Future<void> _load() async {
    if (!mounted) return;
    if (loading) {
      reloadAgain = true;
      return;
    }
    loading = true;
    try {
      // كل الطلبات معاً: انتظار رحلة واحدة للخادم بدل سبع متتالية
      final [gs, mem, comps, reqs, alw, nds] = await Future.wait([
        sb.from('groups').select().eq('code', widget.code),
        sb.from('members').select().eq('group_code', widget.code),
        _completions(),
        sb.from('requests').select().eq('group_code', widget.code),
        sb.from('allowed').select().eq('group_code', widget.code),
        sb.from('nudges').select().eq('group_code', widget.code).eq('day', today),
      ]);
      Json? full;
      Json? prev;
      if (gs.isNotEmpty) {
        full = _groupJson(gs.first);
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
            'isPublic': p['is_public'] == true,
          };
        }
      }

      final done = <String, Map<String, bool>>{};
      for (final c in comps) {
        (done[c['user_id'] as String] ??= <String, bool>{})[c['day'] as String] = true;
      }
      Json? mine;
      for (final a in alw) {
        if (a['user_id'] == uid) mine = {'name': a['name']};
      }

      if (!mounted) return;
      // إشعار إذا انتقلت قيادة المجموعة
      if (loaded && group != null && full != null && group!['ownerUid'] != full['ownerUid']) {
        if (full['ownerUid'] == uid) {
          _snack(tr('صرت مضيف المجموعة'));
        } else {
          final nm = mem.where((m) => m['user_id'] == full!['ownerUid']).map((m) => '${m['name']}').firstOrNull;
          if (nm != null) _snack(trf('صار «{0}» مضيف المجموعة', [nm]));
        }
      }
      // إشعار بقية الأعضاء إذا غادر أحدهم المجموعة
      if (loaded) {
        final now = {for (final m in mem) m['user_id']};
        for (final old in members) {
          if (!now.contains(old['id']) && old['id'] != uid) {
            _snack(trf('{0} غادر المجموعة', ['${old['name']}']));
          }
        }
      }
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
          setPublic = full['isPublic'] == true;
        }
      });
      _saveCache();
      // العضو لا يحتاج رمز الدعوة في الرابط: بدونه يفتح التحديث على الرئيسية
      if (me != null && parseCode(Uri.base.queryParameters['g'] ?? '') == widget.code) forgetInviteUrl();
      _maybeAutoJoin();
    } catch (e) {
      if (mounted) {
        setState(() {
          err = tr('تعذر تحميل البيانات. تأكد من الاتصال بالإنترنت.');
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
      if (m['id'] == id) return (m['name'] as String?) ?? tr('أحد الأعضاء');
    }
    return tr('أحد الأعضاء');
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

  /// مغادرة المجموعة: بلا موافقة المضيف. تُحذف إنجازاتي وعضويتي وموافقتي، ويصل التحديث لبقية الأعضاء.
  /// أقدم عضو انضم بعد المضيف (يصير المضيف إذا غادر المضيف).
  Json? get _successor {
    final others = members.where((m) => m['id'] != uid).toList()
      ..sort((a, b) => (a['joinedAt'] as int).compareTo(b['joinedAt'] as int));
    return others.isEmpty ? null : others.first;
  }

  /// مغادرة المجموعة بلا موافقة المضيف. إذا غادر المضيف تنتقل القيادة لأقدم عضو بعده،
  /// وإذا لم يبق أحد تُحذف المجموعة (الدالة leave_group في الخادم).
  Future<void> _leaveGroup() async {
    final next = isOwner ? _successor : null;
    final body = !isOwner
        ? tr('ستخرج من المجموعة وتُحذف علامات إنجازك فيها. يمكنك الانضمام مرة أخرى برابط الدعوة.')
        : next != null
            ? trf('أنت المضيف. إذا غادرت صار «{0}» مضيف المجموعة.', ['${next['name']}'])
            : tr('أنت المضيف ولا يوجد أعضاء غيرك، فستُحذف المجموعة إذا غادرت.');
    final ok = await _confirm(tr('مغادرة المجموعة؟'), body, tr('مغادرة'));
    if (ok != true) return;
    try {
      await sb.rpc('leave_group', params: {'gcode': widget.code});
      _snack(tr('غادرت المجموعة'));
      widget.onLeave(); // تختفي من قائمة مجموعاتي على هذا الجهاز
    } catch (_) {
      _snack(tr('ما انحفظ. جرّب مرة ثانية.'));
    }
  }

  /// حذف المجموعة نهائياً (للمضيف فقط): تُحذف كل سجلاتها لجميع الأعضاء.
  Future<void> _deleteGroup() async {
    final ok = await _confirm(tr('حذف المجموعة؟'),
        tr('ستُحذف المجموعة وكل إنجازات أعضائها نهائياً، ولا يمكن التراجع.'), tr('حذف'));
    if (ok != true) return;
    try {
      await sb.rpc('delete_group', params: {'gcode': widget.code});
      _snack(tr('حُذفت المجموعة'));
      widget.onLeave();
    } catch (_) {
      _snack(tr('ما انحفظ. جرّب مرة ثانية.'));
    }
  }

  Future<bool?> _confirm(String title, String body, String action) => showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(tr('إلغاء'))),
            FilledButton(
              onPressed: () => Navigator.of(c).pop(true),
              style: FilledButton.styleFrom(backgroundColor: Theme.of(c).colorScheme.error),
              child: Text(action),
            ),
          ],
        ),
      );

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
    final name = (allowed?['name'] as String?) ?? widget.prefs.getString('name') ?? tr('المضيف');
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
        final pl = info == null ? null : planFor(info, today);
        if (pl != null) await logPages(widget.prefs, pl.to - pl.from + 1);
        _snack(tr('تقبل الله، تم تسجيل وردك'));
      } else {
        await sb
            .from('completions')
            .delete()
            .eq('group_code', widget.code)
            .eq('user_id', uid)
            .eq('day', today);
      }
    } catch (_) {
      _snack(tr('ما انحفظ. جرّب مرة ثانية.'));
    }
    _load();
  }

  Future<void> _nudge(Json m) async {
    try {
      final r = await sb.rpc('nudge_member',
          params: {'gcode': widget.code, 'target': m['id'], 'p_day': today});
      final name = m['name'] ?? tr('العضو');
      _snack(switch (r) {
        'app_only' => trf('إشعارات الموقع غير مفعّلة عند {0}، فسيظهر التذكير داخل التطبيق', [name]),
        'wait' => tr('تذكيرك السابق في الطريق. يمكنك تكراره بعد دقيقة.'),
        'done' => trf('ورد اليوم مكتمل عند {0}', [name]),
        _ => trf('أرسلت تذكير ل{0}', [name]),
      });
      _load();
    } catch (_) {
      _snack(tr('ما انرسل التذكير'));
    }
  }

  Future<void> _requestJoin() async {
    if (!await requireSignIn(context, reason: tr('سجّل دخولك لتنضم إلى الختمة الجماعية'))) return;
    if (!mounted) return;
    final name = clip(joinNameC.text.trim(), 24);
    if (name.isEmpty) {
      _snack(tr('اكتب اسمك'));
      return;
    }
    try {
      if (isPublic) {
        // مجموعة عامة: انضمام مباشر بلا موافقة
        await sb.from('members').insert({'group_code': widget.code, 'user_id': uid, 'name': name});
        await widget.prefs.setString('name', name);
        _snack(tr('انضممت للمجموعة'));
        _load();
        return;
      }
      await sb.from('requests').upsert(
        {'group_code': widget.code, 'user_id': uid, 'name': name},
        onConflict: 'group_code,user_id',
      );
      await widget.prefs.setString('name', name);
      _snack(tr('أرسلنا طلبك للمضيف'));
      _load();
    } catch (_) {
      _snack(tr('ما انرسل الطلب. جرّب مرة ثانية.'));
    }
  }

  Future<void> _cancelRequest() async {
    try {
      await sb.from('requests').delete().eq('group_code', widget.code).eq('user_id', uid);
      _load();
    } catch (_) {
      _snack(tr('ما انلغى الطلب'));
    }
  }

  Future<void> _approve(Json r) async {
    try {
      await sb.from('allowed').upsert(
        {'group_code': widget.code, 'user_id': r['id'], 'name': r['name'] ?? tr('عضو')},
        onConflict: 'group_code,user_id',
        ignoreDuplicates: true, // الجدول بلا صلاحية update، وبدونها يُرفض الطلب كله
      );
      await sb
          .from('requests')
          .delete()
          .eq('group_code', widget.code)
          .eq('user_id', r['id'] as String);
      _snack(trf('تمت الموافقة على {0}', [r['name'] ?? tr('العضو')]));
      _load();
    } catch (_) {
      _snack(tr('ما قدرنا نوافق. جرّب مرة ثانية.'));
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
      _snack(tr('ما قدرنا نرفض الطلب'));
    }
  }

  Future<void> _removeMember(Json m) async {
    final id = m['id'] as String;
    if (kickConfirm != id) {
      setState(() => kickConfirm = id);
      kickTimer?.cancel();
      kickTimer = Timer(Duration(seconds: 4), () {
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
      _snack(trf('تمت إزالة {0}', [m['name'] ?? tr('العضو')]));
      _load();
    } catch (_) {
      _snack(tr('ما قدرنا نزيله. جرّب مرة ثانية.'));
    }
  }

  Future<void> _saveSettings() async {
    final v = int.tryParse(setPpdC.text.trim());
    if (v == null || v < 1 || v > 604) {
      _snack(tr('اكتب عدد صفحات صحيح بين ١ و ٦٠٤'));
      return;
    }
    final n = clip(setNameC.text.trim(), 40);
    try {
      await sb.from('groups').update({
        'name': n.isEmpty ? tr('ختمة القروب') : n,
        'pages_per_day': v,
        'start_date': setStart,
        'is_public': setPublic,
      }).eq('code', widget.code);
      _snack(tr('تم الحفظ'));
      _load();
    } catch (_) {
      _snack(tr('ما قدرنا نحفظ الإعدادات'));
    }
  }

  Future<void> _pickStart() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: parseKey(setStart),
      firstDate: now.subtract(Duration(days: 365)),
      lastDate: now.add(Duration(days: 365 * 2)),
    );
    if (d != null) setState(() => setStart = dateKey(d));
  }

  String get _inviteText {
    final b = StringBuffer(
        trf('انضم لختمتنا «{0}» على تطبيق الرفيق الصالح.\nالرمز: {1}', [info?['name'] ?? tr('ختمة القروب'), widget.code]));
    if (webUrl.isNotEmpty) b.write(trf('\nأو افتح: {0}/?g={1}', [webUrl, widget.code]));
    return b.toString();
  }

  /// قائمة المشاركة في الجهاز (أي تطبيق). إن لم تتوفر (كمبيوتر) تُنسخ الدعوة.
  Future<void> _shareInvite() async {
    try {
      final r = await SharePlus.instance.share(ShareParams(text: _inviteText));
      if (r.status == ShareResultStatus.unavailable) await _copyInvite();
    } catch (_) {
      await _copyInvite();
    }
  }

  Future<void> _copyInvite() async {
    await Clipboard.setData(ClipboardData(text: _inviteText));
    _snack(tr('نُسخت الدعوة'));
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

  /// هل أنهى الجميع ورد ذلك اليوم؟ (يُحسب لكل يوم من كان عضواً فيه)
  bool _allDone(String day) {
    final active = members.where((m) {
      final j = m['joinedAt'] as int?;
      return j == null || dateKey(DateTime.fromMillisecondsSinceEpoch(j)).compareTo(day) <= 0;
    });
    return active.isNotEmpty && active.every((m) => doneOn(m, day));
  }

  /// أيام خريطة استمرار المجموعة.
  Set<String> _groupDays() => {
        for (final m in members)
          if (m['done'] is Map)
            for (final k in (m['done'] as Map).keys) '$k',
      }.where(_allDone).toSet();

  /// «سلسلة المجموعة»: عدد الأيام المتتالية التي أنهى فيها كل الأعضاء وردهم.
  int _groupStreak() {
    if (members.isEmpty || info == null) return 0;
    final start = info!['startDate'] as String;
    var k = _allDone(today) ? today : addDays(today, -1);
    var n = 0;
    while (dayDiff(start, k) >= 0 && _allDone(k)) {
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
      if (widget.switcher != null) widget.switcher!,
      SegmentedButton<int>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(value: 0, label: Text(tr('اليوم')), icon: Icon(Icons.today)),
          ButtonSegment(
            value: 1,
            label: Text(pending > 0 ? trf('القروب ({0})', [arNum(pending)]) : tr('القروب')),
            icon: Icon(Icons.groups),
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
      if (info != null && members.isNotEmpty) parts.add(YearHeatmap.group(days: _groupDays()));
    } else {
      if (me != null || isOwner) parts.add(_shareCard());
      final hb = _hostCard();
      if (hb != null) parts.add(hb);
      if (info != null && members.isNotEmpty) parts.add(_roster());
      if (isOwner) parts.add(_settingsCard());
      final red = Theme.of(context).colorScheme.error;
      parts.add(Center(
        child: me != null || isOwner
            ? Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
                TextButton.icon(
                  onPressed: _leaveGroup,
                  style: TextButton.styleFrom(foregroundColor: red),
                  icon: Icon(Icons.logout),
                  label: Text(tr('مغادرة المجموعة')),
                ),
                if (isOwner)
                  TextButton.icon(
                    onPressed: _deleteGroup,
                    style: TextButton.styleFrom(foregroundColor: red),
                    icon: Icon(Icons.delete_outline),
                    label: Text(tr('حذف المجموعة')),
                  ),
              ])
            : TextButton(
                onPressed: widget.onLeave,
                child: Text(tr('إخفاء هذه المجموعة من هذا الجهاز')),
              ),
      ));
    }

    return Scaffold(
      appBar: isWide(context)
          ? null
          : AppBar(
              title: Text((info?['name'] as String?) ?? tr('الرفيق الصالح')),
              actions: [
                LangSwitch(),
                SizedBox(width: 8),
                ThemeSwitch(),
                IconButton(
                  tooltip: tr('ما هي الختمة الجماعية؟'),
                  onPressed: () => showKhatmaInfo(context),
                  icon: Icon(Icons.help_outline),
                ),
                SizedBox(width: 4),
              ],
            ),
      body: PageColumn(children: [
        if (isWide(context))
          Row(children: [
            if (Navigator.of(context).canPop()) const BackButton(),
            Expanded(
              child: Text((info?['name'] as String?) ?? tr('الرفيق الصالح'),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            ),
            KhatmaInfoChip(),
          ]),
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
      // وميض بدل مؤشر التحميل
      return Panel(
        child: Shimmer(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SkeletonBox(width: 160, height: 20),
            SizedBox(height: 16),
            SkeletonBox(height: 12),
            SizedBox(height: 12),
            SkeletonBox(width: 220, height: 12),
            SizedBox(height: 16),
            SkeletonBox(height: 48, radius: 14),
          ]),
        ),
      );
    }
    if (info == null) {
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('ما لقينا هذا القروب'), style: tt.titleMedium),
            SizedBox(height: 8),
            Text(tr('تأكد من الرمز، أو ابدأ ختمة جديدة.'), style: sub),
            SizedBox(height: 12),
            FilledButton(onPressed: widget.onLeave, child: Text(tr('الرجوع للبداية'))),
          ],
        ),
      );
    }
    final p = planFor(info, today);
    if (p == null) return Panel(child: Text(tr('إعدادات الختمة ناقصة.'), style: sub));

    if (p.state == PlanState.before) {
      return Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(longDate(today), style: sub),
          SizedBox(height: 8),
          Text(tr('تبدأ الختمة'), style: sub),
          Text(longDate(info!['startDate'] as String),
              style: tt.headlineMedium?.copyWith(color: cs.primary, fontWeight: FontWeight.w700)),
          SizedBox(height: 4),
          Text(trf('الورد اليومي {0} {1}', [arNum(p.ppd), pagesWord(p.ppd)]), style: sub),
        ]),
      );
    }
    if (p.state == PlanState.finished) {
      return Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('اكتملت الختمة'), style: tt.titleMedium),
          SizedBox(height: 8),
          Text(tr('تقبل الله منا ومنكم'),
              style: tt.headlineMedium?.copyWith(color: cs.primary, fontWeight: FontWeight.w700)),
          SizedBox(height: 4),
          Text(trf('خلصتوا {0} صفحة خلال {1} يوم.', [arNum(p.total), arNum(p.days)]), style: sub),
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
            ? tr('طلبك وصل للمضيف. انتظر الموافقة.')
            : isPublic
                ? tr('انضم من الأسفل مباشرة.')
                : tr('اطلب الانضمام من الأسفل، والمضيف يوافق عليك.'),
        style: sub,
      );
    } else {
      action = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FilledButton.icon(
          onPressed: () => _openReader(p, done),
          icon: Icon(Icons.menu_book),
          label: Text(tr('اقرأ وردك')),
          style: FilledButton.styleFrom(
            minimumSize: Size.fromHeight(56),
            textStyle: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        SizedBox(height: 12),
        // بعد الإنهاء: يكمل من بعد ورد المجموعة إن وجد نشاطاً (ورد الغد للمجموعة لا يتغيّر)
        if (done && p.to < 604) ...[
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ReaderScreen(initialPage: p.to + 1, prefs: widget.prefs),
            )),
            icon: Icon(Icons.add),
            label: Text(tr('عندك نشاط؟ أكمل القراءة')),
          ),
          SizedBox(height: 12),
        ],
        if (done)
          FilledButton.tonalIcon(
            onPressed: _toggleDone,
            icon: Icon(Icons.check_circle),
            label: Text(tr('أنهيت ورد اليوم · اضغط للتراجع')),
            style: FilledButton.styleFrom(minimumSize: Size.fromHeight(52)),
          )
        else
          OutlinedButton.icon(
            onPressed: _toggleDone,
            icon: Icon(Icons.check),
            label: Text(tr('أنهيت وردي')),
            style: OutlinedButton.styleFrom(minimumSize: Size.fromHeight(52)),
          ),
      ]);
    }

    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(trf('ورد اليوم · {0}', [longDate(today)]), style: sub),
        SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(rangeText,
                style: tt.displayMedium?.copyWith(color: cs.primary, fontWeight: FontWeight.w500)),
            SizedBox(width: 8),
            Text(p.from == p.to ? tr('صفحة') : tr('صفحات'),
                style: tt.titleMedium?.copyWith(color: cs.onSurfaceVariant)),
          ],
        ),
        Text(trf('اليوم {0} من {1} · {2} {3}', [arNum(p.idx + 1), arNum(p.days), arNum(n), pagesWord(n)]),
            style: sub),
        if (streakN > 0) ...[
          SizedBox(height: 8),
          Row(children: [
            Icon(Icons.local_fire_department, size: 20, color: cs.primary),
            SizedBox(width: 4),
            Text(trf('{0} {1} متتالية', [arNum(streakN), streakN == 1 ? tr('يوم') : tr('أيام')]),
                style: TextStyle(color: cs.primary, fontWeight: FontWeight.w500)),
          ]),
        ],
        if (count > 1 && _groupStreak() > 0) ...[
          SizedBox(height: 8),
          Row(children: [
            Icon(Icons.groups, size: 20, color: cs.secondary),
            SizedBox(width: 4),
            Flexible(
              child: Text(trf('{0} يوماً متتالياً أنهى الجميع وردهم', [arNum(_groupStreak())]),
                  style: TextStyle(color: cs.secondary, fontWeight: FontWeight.w500)),
            ),
          ]),
        ],
        SizedBox(height: 16),
        action,
        if (count > 0) ...[
          SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(tr('أنهوا ورد اليوم'), style: sub),
            Text(trf('{0} من {1}', [arNum(finished), arNum(count)]), style: sub),
          ]),
          SizedBox(height: 8),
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
    return BannerBox(trf('{0} {1}: يلا ورد اليوم', [names.join(tr('، ')), names.length > 1 ? tr('يذكرونك') : tr('يذكرك')]));
  }

  Widget? _joinCard() {
    final p = planFor(info, today);
    if (info == null || !loaded || me != null || isOwner) return null;
    if (p != null && p.state == PlanState.finished) return null;
    final tt = Theme.of(context).textTheme;
    final sub = _subStyle(context);

    if (allowed != null) {
      return Panel(child: Text(tr('تمت الموافقة، جاري انضمامك…'), style: sub));
    }
    if (myRequest != null) {
      return Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('بانتظار موافقة المضيف'), style: tt.titleMedium),
          SizedBox(height: 8),
          Text(tr('وصل طلبك. أول ما يوافق عليك تدخل القروب مباشرة.'), style: sub),
          SizedBox(height: 12),
          OutlinedButton(onPressed: _cancelRequest, child: Text(tr('إلغاء الطلب'))),
        ]),
      );
    }
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('انضم للختمة'), style: tt.titleMedium),
        SizedBox(height: 4),
        Text(isPublic ? tr('مجموعة عامة: تنضم مباشرة بدون انتظار.') : tr('مجموعة خاصة: المضيف يوافق على كل عضو جديد.'),
            style: sub),
        SizedBox(height: 16),
        TextField(
          controller: joinNameC,
          maxLength: 24,
          decoration: InputDecoration(
            labelText: tr('الاسم اللي يظهر لأصحابك'),
            counterText: '',
          ),
        ),
        SizedBox(height: 12),
        FilledButton(
          onPressed: _requestJoin,
          style: FilledButton.styleFrom(minimumSize: Size.fromHeight(52)),
          child: Text(isPublic ? tr('انضم الآن') : tr('اطلب الانضمام')),
        ),
      ]),
    );
  }

  Widget _shareCard() {
    final tt = Theme.of(context).textTheme;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('ادعُ أصحابك'), style: tt.titleMedium),
        SizedBox(height: 4),
        Text(isPublic ? tr('مجموعة عامة: كل من يفتح الرابط أو يكتب الرمز ينضم مباشرة.') : tr('اللي يكتب الرمز أو يفتح الرابط يرسل طلب انضمام، والمضيف يوافق عليه.'),
            style: _subStyle(context)),
        SizedBox(height: 12),
        Directionality(
          textDirection: TextDirection.ltr,
          child: SelectableText(trf('الرمز: {0}', [widget.code]), style: tt.titleMedium),
        ),
        SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(padding: EdgeInsets.symmetric(horizontal: 12)),
              onPressed: _shareInvite,
              icon: Icon(Icons.share, size: 20),
              label: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('مشاركة الدعوة'), maxLines: 1)),
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(padding: EdgeInsets.symmetric(horizontal: 12), minimumSize: Size(64, 48)),
              onPressed: _copyInvite,
              icon: Icon(Icons.copy, size: 20),
              label: Text(tr('نسخ الدعوة')),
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
          Text(tr('طلبات الانضمام'), style: tt.titleMedium),
          Text(arNum(reqs.length), style: _subStyle(context)),
        ]),
        SizedBox(height: 8),
        for (final r in reqs)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Expanded(
                child: Text((r['name'] as String?) ?? tr('عضو جديد'),
                    style: tt.bodyLarge?.copyWith(fontWeight: FontWeight.w500)),
              ),
              FilledButton(onPressed: () => _approve(r), child: Text(tr('قبول'))),
              SizedBox(width: 8),
              TextButton(onPressed: () => _decline(r), child: Text(tr('رفض'))),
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
      final name = (m['name'] as String?) ?? tr('عضو');
      final initial = name.isEmpty ? '؟' : String.fromCharCode(name.runes.first);

      final actions = <Widget>[];
      if (active) {
        if (done) {
          actions.add(Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.check_circle, size: 20, color: cs.primary),
            SizedBox(width: 4),
            Text(tr('أنهى'), style: TextStyle(color: cs.primary, fontWeight: FontWeight.w500)),
          ]));
        } else if (isMe) {
          actions.add(Text(tr('ما أنهيت'), style: sub));
        } else if (isMember) {
          final sent = nudges.any((x) => x['from'] == uid && x['to'] == id);
          actions.add(OutlinedButton(
            onPressed: () => _nudge(m),
            child: Text(sent ? tr('كرّر التذكير') : tr('ذكّره')),
          ));
        }
      }
      if (owner && !isMe) {
        final armed = kickConfirm == id;
        actions.add(TextButton(
          onPressed: () => _removeMember(m),
          style: TextButton.styleFrom(foregroundColor: armed ? cs.error : cs.onSurfaceVariant),
          child: Text(armed ? tr('تأكيد الإزالة') : tr('إزالة')),
        ));
      }

      final cd = p != null && p.state != PlanState.before ? completedDays(m, p) : 0;
      rows.add(Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          CircleAvatar(
            backgroundColor: done ? cs.primary : cs.primaryContainer,
            foregroundColor: done ? cs.onPrimary : cs.onPrimaryContainer,
            child: Text(initial),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: name, style: tt.bodyLarge?.copyWith(fontWeight: FontWeight.w500)),
                if (isMe) TextSpan(text: tr('  (أنت)'), style: sub),
                if (isHost) TextSpan(text: tr('  المضيف'), style: sub),
              ])),
              if (p != null && p.state != PlanState.before) ...[
                SizedBox(height: 4),
                Row(children: [
                  DotsRow(_dotStates(m)),
                  SizedBox(width: 12),
                  Text('${arNum(cd)} ${cd == 1 ? tr('يوم') : tr('أيام')}', style: sub),
                ]),
                SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: (cd / p.days).clamp(0.0, 1.0),
                        minHeight: 8,
                      ),
                    ),
                  ),
                  SizedBox(width: 8),
                  Text(trf('{0}٪', [arNum((cd * 100 / p.days).round())]), style: sub),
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
        padding: EdgeInsets.symmetric(horizontal: 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(tr('الأعضاء'), style: tt.titleSmall),
          Text(arNum(members.length), style: sub),
        ]),
      ),
      SizedBox(height: 8),
      SoftCard(
        child: Column(children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1),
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
      return trf('تخلص الختمة في {0} يوم', [arNum((604 / v).ceil())]);
    }();
    return SoftCard(
        child: ExpansionTile(
        title: Text(tr('إعدادات الختمة (للمضيف)')),
        shape: Border(),
        collapsedShape: Border(),
        childrenPadding: EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          TextField(
            controller: setNameC,
            maxLength: 40,
            decoration: InputDecoration(
              labelText: tr('اسم القروب'),
              counterText: '',
            ),
          ),
          SizedBox(height: 12),
          TextField(
            controller: setPpdC,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: tr('الصفحات في اليوم'),
            ),
          ),
          if (days.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(days, style: _subStyle(context)),
              ),
            ),
          SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickStart,
            icon: Icon(Icons.event),
            label: Text(trf('تاريخ البداية: {0}', [longDate(setStart)])),
            style: OutlinedButton.styleFrom(minimumSize: Size.fromHeight(52)),
          ),
          SizedBox(height: 12),
          PrivacyChoice(value: setPublic, onChanged: (v) => setState(() => setPublic = v)),
          SizedBox(height: 16),
          FilledButton(
            onPressed: _saveSettings,
            style: FilledButton.styleFrom(minimumSize: Size.fromHeight(52)),
            child: Text(tr('حفظ الإعدادات')),
          ),
        ],
      ),
    );
  }
}

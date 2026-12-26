import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'account_sync.dart';
import 'daily_tasks.dart';
import 'data.dart';
import 'i18n.dart';
import 'notifier.dart';
import 'seasons.dart';

/// نتيجة طلب واحد لرفيق.
class AgentReply {
  final List<Map<String, dynamic>> content;
  final String? stopReason;
  final int? remaining;
  final String? error; // limit / signin_required / no_api_key / ai_error / network
  const AgentReply(this.content, this.stopReason, this.remaining, this.error);
}

/// منطق رفيق على الجهاز: سياق المستخدم، وتنفيذ الأدوات، والاتصال بالخادم.
class RafeeqAgent {
  final SharedPreferences p;
  RafeeqAgent(this.p);

  String get today => dateKey(DateTime.now());

  // ---------- المهام ----------
  List<Map<String, dynamic>> get tasks {
    try {
      final raw = p.getString('tasks');
      if (raw == null) return [];
      return [for (final e in jsonDecode(raw) as List) Map<String, dynamic>.from(e as Map)];
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveTasks(List<Map<String, dynamic>> l) async {
    await p.setString('tasks', jsonEncode(l));
    unawaited(Notifier.tasksChanged(p));
    accountTick.value++;
    AccountSync.push();
  }

  String? _dueKey(String? due) {
    if (due == null || due.isEmpty) return null;
    if (due == 'today') return today;
    if (due == 'tomorrow') return addDays(today, 1);
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(due)) return due;
    return null;
  }

  Future<String> addTask(String title, {String? due}) async {
    final t = clip(title.trim(), 80);
    if (t.isEmpty) return 'error: empty title';
    final l = tasks;
    final d = _dueKey(due);
    l.insert(0, {
      'id': DateTime.now().microsecondsSinceEpoch,
      't': t,
      'd': false,
      if (d != null) 'due': d,
    });
    await _saveTasks(l);
    return 'added task "$t"${d != null ? ' due $d' : ''}';
  }

  /// المهام اليومية الافتراضية.
  Future<void> addDailyDefaults() async {
    final existing = tasks.map((e) => '${e['t']}').toSet();
    for (final t in [
      tr('أذكار الصباح (٧:٠٠ صباحاً)'),
      tr('أذكار المساء'),
      tr('قراءة سورة الملك'),
    ]) {
      if (!existing.contains(t)) await addTask(t);
    }
  }

  // ---------- التذكيرات ----------
  static const _keys = {
    'wird': [NKey.wirdOn, NKey.wirdH, NKey.wirdM, 20, false],
    'mulk': [NKey.mulkOn, NKey.mulkH, NKey.mulkM, 21, false],
    'morning': [NKey.amOn, NKey.amH, NKey.amM, 7, true],
    'evening': [NKey.pmOn, NKey.pmH, NKey.pmM, 19, true],
    'sunnah': [NKey.sunnahOn, null, null, 20, true],
  };

  Map<String, dynamic> get reminders => {
        for (final e in _keys.entries)
          e.key: {
            'on': p.getBool(e.value[0] as String) ?? (e.value[4] as bool),
            if (e.value[1] != null)
              'time':
                  '${pad2(p.getInt(e.value[1] as String) ?? e.value[3] as int)}:${pad2(p.getInt(e.value[2] as String) ?? 0)}',
          }
      };

  Future<String> setReminder(String kind, {bool? enabled, String? time}) async {
    final k = _keys[kind];
    if (k == null) return 'error: unknown reminder';
    if (enabled != null) await p.setBool(k[0] as String, enabled);
    if (time != null && k[1] != null) {
      final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(time.trim());
      if (m == null) return 'error: time must be HH:MM';
      final h = int.parse(m[1]!), mi = int.parse(m[2]!);
      if (h > 23 || mi > 59) return 'error: invalid time';
      await p.setInt(k[1] as String, h);
      await p.setInt(k[2] as String, mi);
      if (enabled == null) await p.setBool(k[0] as String, true);
    }
    if (p.getBool(k[0] as String) ?? false) await Notifier.askPermission();
    await Notifier.apply(p);
    accountTick.value++;
    AccountSync.push();
    return 'reminder $kind is now ${jsonEncode(reminders[kind])}';
  }

  // ---------- الزكاة ----------
  /// حساب زكاة المال: ٢٫٥٪ من صافي المال إذا بلغ النصاب.
  /// النصاب: ٨٥ غرام ذهب أو ٥٩٥ غرام فضة.
  static Map<String, dynamic> zakat(Map<String, dynamic> a) {
    double n(String k) => ((a[k] as num?) ?? 0).toDouble();
    final metal = a['nisab_metal'] == 'silver' ? 'silver' : 'gold';
    final grams = metal == 'gold' ? 85.0 : 595.0;
    final price = n('price_per_gram');
    final assets = n('cash') + n('gold_silver_value') + n('investments') + n('trade_goods') + n('receivables');
    final net = assets - n('debts');
    final nisab = grams * price;
    final reaches = price > 0 && net >= nisab;
    double r2(double x) => (x * 100).roundToDouble() / 100;
    return {
      'total_assets': r2(assets),
      'debts': r2(n('debts')),
      'net_zakatable': r2(net),
      'nisab_metal': metal,
      'nisab_grams': grams,
      'nisab_value': r2(nisab),
      'reaches_nisab': reaches,
      'zakat_due': reaches ? r2(net * 0.025) : 0,
      'rate': '2.5%',
      'currency': a['currency'] ?? '',
      'note': 'Zakat is due only if a full Hijri year has passed on the money while at or above nisab.',
    };
  }

  // ---------- الورد ----------
  Map<String, dynamic> get wird {
    final ppd = p.getInt('pw_ppd');
    final days = [...(p.getStringList('pw_done') ?? const <String>[])]..sort();
    final last = days.isNotEmpty ? days.last : null;
    final base = last ?? p.getString('pw_start');
    final missed = base == null ? 0 : (dayDiff(base, today) - 1).clamp(0, 9999);
    return {
      'pages_per_day': ppd,
      'last_done': last,
      'done_today': last == today,
      'days_missed_in_a_row': ppd == null ? null : missed,
      'total_days_done': days.length,
    };
  }

  bool get missedTwoDays {
    final w = wird;
    return w['pages_per_day'] != null && (w['days_missed_in_a_row'] as int? ?? 0) >= 2;
  }

  Map<String, dynamic> context(List<String> introShown) => {
        'today': today,
        'local_time': '${pad2(DateTime.now().hour)}:${pad2(DateTime.now().minute)}',
        'timezone_offset_hours': DateTime.now().timeZoneOffset.inMinutes / 60,
        'weekday': DateTime.now().weekday,
        'hijri_today': hijriToday(),
        'tasks': [
          for (final t in tasks.take(30)) {'title': t['t'], 'done': t['d'] == true, if (t['due'] != null) 'due': t['due']}
        ],
        'reminders': reminders,
        'daily_tasks': {'titles': dailyTasks(p), 'added_every_day_at_hour': dailyHour(p)},
        'personal_wird': wird,
        'tomorrow': [for (final e in tomorrowSeasons()) e.title],
        if (introShown.isNotEmpty) 'messages_rafeeq_already_showed': introShown,
      };

  // ---------- تخفيف الهموم ----------
  /// رقم المرة: يغيّر الآية والحديث إذا رجع المستخدم لنفس الشعور. على الجهاز فقط، ولا يُحفظ الشعور نفسه.
  int nextComfort() {
    final n = (p.getInt('comfort_turn') ?? -1) + 1;
    p.setInt('comfort_turn', n);
    return n;
  }

  // ---------- الأدوات ----------
  /// ينفذ أداة ويرجع النتيجة (نص يُرسل للنموذج) ووصفاً قصيراً يظهر للمستخدم.
  Future<(String, String?)> runTool(String name, Map<String, dynamic> input) async {
    switch (name) {
      case 'add_task':
        final r = await addTask('${input['title'] ?? ''}', due: input['due'] as String?);
        return (r, trf('أضفت مهمة: {0}', [input['title']]));
      case 'set_reminder':
        final r = await setReminder('${input['kind']}',
            enabled: input['enabled'] as bool?, time: input['time'] as String?);
        return (r, r.startsWith('error') ? null : tr('حدّثت التذكير'));
      case 'daily_tasks':
        final r = await manageDailyTasks(p, '${input['action'] ?? 'list'}',
            title: input['title'] as String?, hour: (input['hour'] as num?)?.toInt());
        unawaited(Notifier.tasksChanged(p));
        return (r, r.startsWith('error') || input['action'] == 'list' ? null : tr('حدّثت مهامك اليومية'));
      case 'calculate_zakat':
        return (jsonEncode(zakat(input)), tr('حسبت الزكاة'));
      case 'suggest_replies':
        return ('shown', null);
      default:
        return ('error: unknown tool', null);
    }
  }

  // ---------- الخادم ----------
  Future<AgentReply> send(List<Map<String, dynamic>> messages, List<String> introShown) async {
    try {
      final res = await Supabase.instance.client.functions.invoke('rafeeq', body: {
        'messages': messages,
        'context': context(introShown),
        'caps': ['comfort'], // ما تعرفه هذه النسخة من الأدوات الجديدة
        'lang': appLang.value,
      });
      final d = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{};
      if (d['error'] != null) return AgentReply(const [], null, d['remaining'] as int?, '${d['error']}');
      return AgentReply(
        [for (final c in (d['content'] as List? ?? const [])) Map<String, dynamic>.from(c as Map)],
        d['stop_reason'] as String?,
        d['remaining'] as int?,
        null,
      );
    } on FunctionException catch (e) {
      final det = e.details is Map ? Map<String, dynamic>.from(e.details as Map) : <String, dynamic>{};
      return AgentReply(const [], null, det['remaining'] as int?, '${det['error'] ?? 'ai_error'}');
    } catch (_) {
      return const AgentReply([], null, null, 'network');
    }
  }
}

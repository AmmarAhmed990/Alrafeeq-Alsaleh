import 'package:shared_preferences/shared_preferences.dart';

import 'content.dart' show plainText;
import 'daily_tasks.dart';
import 'data.dart';
import 'notifier_keys.dart';
import 'prayer_core.dart';
import 'surahs.dart';
import 'task_link.dart';

/// تذكير بالمهام التي لم تكتمل: مرتان لكل مهمة، وفي وقتها فقط.
/// أذكار المساء بعد العصر، والصباح صباحاً، والملك والوتر ليلاً، والكهف يوم الجمعة، والصيام في الليلة السابقة.
/// والمهام التي يصلح لها أي وقت (الورد، المذاكرة…) عصراً ومساءً. بلا ذكاء اصطناعي ولا إنترنت.
class TaskReminder {
  final DateTime at;
  final List<String> titles;
  final bool tomorrow; // تذكير بمهمة الغد (الصيام)
  const TaskReminder(this.at, this.titles, {this.tomorrow = false});
}

enum _When { morning, midday, evening, night, kahf, fridayMorning, fast, any }

/// التذكير العام المقابل للمهمة (من حسابي ← التذكيرات): إن كان مفعّلاً فهو أحد التذكيرين.
const _general = {
  'morning': (NKey.amOn, NKey.amH, NKey.amM, 7, true),
  'evening': (NKey.pmOn, NKey.pmH, NKey.pmM, 19, true),
  'mulk': (NKey.mulkOn, NKey.mulkH, NKey.mulkM, 21, false),
  'witr': (NKey.witrOn, NKey.witrH, NKey.witrM, 22, false),
  'wird': (NKey.wirdOn, NKey.wirdH, NKey.wirdM, 20, false),
};

final _mulkPage = surahStartPage[66], _kahfPage = surahStartPage[17];

/// وقت المهمة، ومفتاح التذكير العام المقابل لها إن وُجد.
(_When, String?) _classify(String title) {
  final t = ' ${plainText(title)} ';
  bool has(String re) => RegExp(re).hasMatch(t);
  if (has(r' (ال)?(صيام|صوم|اصوم) |fasting| fast ')) return (_When.fast, null);
  final l = taskLink(title);
  if (l != null) {
    if (l.target == TaskTarget.adhkar) {
      switch (l.category!.id) {
        case 'morning':
          return (_When.morning, 'morning');
        case 'evening':
          return (_When.evening, 'evening');
        case 'sleep':
          return (_When.night, null);
      }
    }
    if (l.target == TaskTarget.page && !has('حفظ|مراجعه|memor|revis')) {
      if (l.page == _mulkPage) return (_When.night, 'mulk');
      if (l.page == _kahfPage) return (_When.kahf, null);
    }
    if (l.target == TaskTarget.wird) return (_When.any, 'wird');
  }
  if (has('صلاه الجمعه|غسل الجمعه|خطبه الجمعه|friday prayer')) return (_When.fridayMorning, null);
  if (has(r' (ال)?وتر |witr')) return (_When.night, 'witr');
  if (has(r'قيام (ال)?ليل| (ال)?قيام $|تهجد|تراويح|قبل النوم|العشاء|الليل|night|taraweeh|bed')) return (_When.night, null);
  if (has(r'صباح|الضحي| ضحي |فطور|الفجر|morning|duha|breakfast|fajr')) return (_When.morning, null);
  if (has(r'الظهر|الغداء|noon|lunch|dhuhr')) return (_When.midday, null);
  if (has(r'المساء|العصر|المغرب|evening')) return (_When.evening, null);
  return (_When.any, null);
}

List<DateTime> _slots(SharedPreferences p, String title, DateTime day) {
  DateTime at(int h, int m) => DateTime(day.year, day.month, day.day, h, m);
  final (kind, general) = _classify(title);
  final friday = day.weekday == DateTime.friday;
  var out = switch (kind) {
    _When.morning => [at(8, 0), at(10, 30)],
    _When.midday => [at(13, 0), at(14, 30)],
    _When.night => [at(21, 30), at(22, 30)],
    _When.kahf => friday ? [at(10, 30), at(16, 0)] : <DateTime>[],
    _When.fridayMorning => friday ? [at(9, 30), at(11, 0)] : <DateTime>[],
    _When.fast => <DateTime>[], // في الليلة السابقة، انظر taskReminders
    _When.evening || _When.any => [at(17, 0), at(19, 30)],
  };
  // أذكار المساء بعد دخول العصر (في الصيف قد يتأخر خارج السعودية)
  if (kind == _When.evening && hasLocation(p)) {
    final asr = prayerTimesFor(p, day)?.asr.toLocal().add(const Duration(minutes: 20));
    if (asr != null && asr.isAfter(out.first)) out = [DateTime(asr.year, asr.month, asr.day, asr.hour, asr.minute), out.last];
    if (!out.last.isAfter(out.first)) out = [out.first];
  }
  final g = _general[general];
  if (g != null && out.length > 1 && (p.getBool(g.$1) ?? g.$5)) {
    final r = at(p.getInt(g.$2) ?? g.$4, p.getInt(g.$3) ?? 0);
    final a = out.first.difference(r).abs(), b = out.last.difference(r).abs();
    out = [a >= b ? out.first : out.last];
  }
  return out;
}

/// اليوم الذي تُصام فيه المهمة: تاريخها، أو الاثنين/الخميس القادم من نصها.
DateTime? _fastDay(String title, String? date, DateTime day) {
  if (date != null) return parseKey(date);
  final t = plainText(title);
  final next = DateTime(day.year, day.month, day.day + 1);
  final mon = RegExp('الاثنين|الإثنين|monday').hasMatch(t), thu = RegExp('الخميس|thursday').hasMatch(t);
  if (!mon && !thu) return next;
  return (mon && next.weekday == DateTime.monday) || (thu && next.weekday == DateTime.thursday) ? next : null;
}

/// التذكيرات القادمة: اليوم ويومان بعده (تُجدَّد كلما فُتح التطبيق أو تغيّرت مهمة)، ثم تتوقف.
List<TaskReminder> taskReminders(SharedPreferences p, {DateTime? now, int days = 3}) {
  final n = now ?? DateTime.now();
  final today = dateKey(n);
  final byTime = <DateTime, List<String>>{}, fasts = <DateTime, List<String>>{};
  final tasks = readTasks(p);
  for (var i = 0; i < days; i++) {
    final day = DateTime(n.year, n.month, n.day + i), key = dateKey(day);
    final seen = <String>{};
    void add(String title, String? date) {
      if (!seen.add(plainText(title))) return;
      if (_classify(title).$1 == _When.fast) {
        final f = _fastDay(title, date, day);
        if (f != null && f == DateTime(day.year, day.month, day.day + 1)) {
          (fasts[DateTime(day.year, day.month, day.day, 21)] ??= []).add(title);
        }
        return;
      }
      if (date != null && date.compareTo(key) > 0) return; // موعدها لم يأتِ
      if (i == 0 && taskDoneInApp(p, title, today)) return;
      for (final s in _slots(p, title, day)) {
        if (s.isAfter(n)) (byTime[s] ??= []).add(title);
      }
    }

    for (final t in tasks) {
      if (t['d'] == true) continue;
      final daily = t['daily'] as String?;
      if (daily != null && daily.compareTo(key) < 0) continue; // نسخة يوم مضى
      add('${t['t']}', daily ?? t['due'] as String?);
    }
    if (i > 0) {
      for (final t in dailyTasks(p)) {
        add(t, null);
      }
    }
  }
  return [
    for (final e in byTime.entries) TaskReminder(e.key, e.value),
    for (final e in fasts.entries)
      if (e.key.isAfter(n)) TaskReminder(e.key, e.value, tomorrow: true),
  ]..sort((a, b) => a.at.compareTo(b.at));
}

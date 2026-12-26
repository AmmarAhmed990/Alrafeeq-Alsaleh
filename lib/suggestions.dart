import 'package:shared_preferences/shared_preferences.dart';

import 'content.dart' show plainText;
import 'daily_tasks.dart';
import 'data.dart';
import 'hijri_dates.dart';
import 'personal_wird.dart';
import 'seasons.dart';
import 'task_link.dart';

/// اقتراح مهمة يناسب اليوم والوقت: الكهف يوم الجمعة، صيام الاثنين، يوم عرفة، أذكار المساء…
/// يُحسب من التاريخ على الجهاز (المتفق عليه فقط)، والمستخدم هو من يضيفه.
class Suggestion {
  final String task, reason, day; // day: اليوم الذي تُضاف له المهمة، وتنتهي بنهايته
  const Suggestion(this.task, this.reason, this.day);
}

const _hideKey = 'sug_hide'; // آخر يوم أخفى فيه المستخدم الاقتراح (على الجهاز فقط)

Future<void> hideSuggestions(SharedPreferences p) => p.setString(_hideKey, dateKey(DateTime.now()));

/// صيام التطوع في يوم معيّن: (المهمة، السبب).
(String, String)? _fast(DateTime d) {
  final h = hijriOf(d);
  if (h == null || !voluntaryFastDay(h.hMonth, h.hDay)) return null;
  if (h.hMonth == 12 && h.hDay == 9) return ('صيام يوم عرفة', 'يوم عرفة، لغير الحاج');
  if (h.hMonth == 1 && h.hDay == 9) return ('صيام تاسوعاء', 'التاسع من محرم');
  if (h.hMonth == 1 && h.hDay == 10) return ('صيام عاشوراء', 'العاشر من محرم');
  if (h.hDay >= 13 && h.hDay <= 15) return ('صيام الأيام البيض', 'الأيام البيض');
  if (d.weekday == DateTime.monday) return ('صيام الاثنين', 'يوم الاثنين');
  if (d.weekday == DateTime.thursday) return ('صيام الخميس', 'يوم الخميس');
  return null;
}

/// كل ما يناسب الآن، الأهم أولاً.
List<Suggestion> suggestionsAt(SharedPreferences p, DateTime now) {
  final h = now.hour, today = dateKey(now);
  final next = DateTime(now.year, now.month, now.day + 1), tomorrow = dateKey(next);
  final hijri = hijriOf(now);
  final out = <Suggestion>[];
  void add(String task, String reason, [String? day]) => out.add(Suggestion(task, reason, day ?? today));

  if (now.weekday == DateTime.friday && h < 18) add('قراءة سورة الكهف', 'يوم الجمعة');
  if (h < 12) {
    if (_fast(now) case (final task, final why)) add(task, why);
  }
  if (h >= 18) {
    if (next.weekday == DateTime.friday) add('قراءة سورة الكهف', 'غداً الجمعة', tomorrow);
    if (_fast(next) case (final task, final why)) add(task, 'غداً: $why', tomorrow);
  }
  if (now.weekday == DateTime.friday && h < 18) add('الإكثار من الصلاة على النبي ﷺ', 'يوم الجمعة');
  if (hijri != null) {
    final m = hijri.hMonth, d = hijri.hDay;
    if (m == 9 && d >= 28) add('إخراج زكاة الفطر', 'آخر رمضان');
    if (m == 9 && h >= 16) add('صلاة التراويح', 'رمضان');
    if (m == 12 && d <= 9) add('التكبير والتهليل والتحميد', 'عشر ذي الحجة');
  }
  // بقية الأيام: ما يناسب الوقت
  if (h >= 4 && h < 11) add('أذكار الصباح', 'وقتها الآن');
  if (h >= 8 && h < 11) add('صلاة الضحى', 'وقتها الآن');
  final pl = personalPlan(p, today);
  if (h >= 11 && h < 16 && pl != null && pl.active && !pl.doneToday) add('قراءة وردي اليوم', 'لم يكتمل بعد');
  if (h >= 16 && h < 21) add('أذكار المساء', 'وقتها الآن');
  if (h >= 20) add('قراءة سورة الملك', 'قبل النوم');
  if (h >= 20) add('صلاة الوتر', 'قبل النوم');
  return out;
}

String _norm(String s) => plainText(s).replaceAll(RegExp(r'[^a-z0-9\u0621-\u064A ]'), '').trim();

bool _same(String a, String b) {
  if (_norm(a) == _norm(b)) return true;
  final x = taskLink(a), y = taskLink(b);
  return x != null && y != null && x.target == y.target && x.category?.id == y.category?.id && x.page == y.page;
}

/// اقتراح واحد غير موجود في المهام ولم يُنجز، أو null. [title] ترجمة نص المهمة.
Suggestion? suggestionNow(SharedPreferences p, List<Map<String, dynamic>> tasks, String Function(String) title,
    {DateTime? now}) {
  final n = now ?? DateTime.now(), today = dateKey(n);
  if (p.getString(_hideKey) == today) return null;
  final titles = [
    for (final t in tasks)
      // المنجزة في يوم سابق لا تمنع الاقتراح
      if (t['d'] != true || t['dd'] == today || t['daily'] == today) '${t['t']}',
    ...dailyTasks(p),
  ];
  for (final s in suggestionsAt(p, n)) {
    if (taskDoneInApp(p, s.task, today)) continue;
    if (titles.any((t) => _same(t, s.task) || _same(t, title(s.task)))) continue;
    return s;
  }
  return null;
}

import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'daily_tasks.dart';
import 'data.dart';

/// الورد الشخصي يُحسب بالتقدّم لا بالتاريخ: ورد اليوم يبدأ من الصفحة التي بعد آخر صفحة قرأها.
/// من لم يقرأ يوماً يبقى على نفس الصفحات في اليوم التالي، فلا تضيع عليه صفحات.
///
/// prefs: pw_ppd (الصفحات يومياً)، pw_page (عدد الصفحات المقروءة من الختمة الحالية)،
/// pw_today ("التاريخ|من|إلى": ما قرأه اليوم، ليظهر بعد الإنجاز)، pw_done (أيام الإنجاز، للسلسلة والخريطة).
class PersonalPlan {
  final int ppd, from, to, read;
  final bool doneToday, finished;
  const PersonalPlan(this.ppd, this.from, this.to, this.read, this.doneToday, this.finished);

  /// اليوم كم من أيام الختمة (تقريبي حسب العدد الحالي).
  int get dayNo => (to / ppd).ceil();
  int get days => (604 / ppd).ceil();
  bool get active => doneToday || !finished;

  /// بعد إنهاء ورد اليوم: يمكنه أن يكمل (ورد إضافي)، والحد الأدنى يبقى عدده المعتاد.
  bool get canContinue => doneToday && read < _total;
  int get extraFrom => read + 1;
  int get extraTo => min(_total, read + ppd);
}

const _total = 604;

/// الصفحات المقروءة. للمستخدمين القدامى (قبل pw_page) تُحسب مرة واحدة من النظام القديم بالتاريخ
/// حتى يرى نفس ورد اليوم الذي كان يراه.
int _readPages(SharedPreferences p, String today, int ppd) {
  final v = p.getInt('pw_page');
  if (v != null) return v.clamp(0, _total);
  final start = p.getString('pw_start');
  if (start == null) return 0;
  final old = planFor({'startDate': start, 'pagesPerDay': ppd, 'totalPages': _total}, today);
  if (old == null || old.state == PlanState.before) return 0;
  if (old.state == PlanState.finished) return _total;
  final doneToday = (p.getStringList('pw_done') ?? const []).contains(today);
  return doneToday ? old.to : old.from - 1;
}

PersonalPlan? personalPlan(SharedPreferences p, String today) {
  final ppd = p.getInt('pw_ppd');
  if (ppd == null || ppd < 1) return null;
  final read = _readPages(p, today, ppd);
  final doneToday = (p.getStringList('pw_done') ?? const []).contains(today);
  if (doneToday) {
    final t = (p.getString('pw_today') ?? '').split('|');
    if (t.length == 3 && t[0] == today) {
      return PersonalPlan(ppd, int.parse(t[1]), int.parse(t[2]), read, true, read >= _total);
    }
    return PersonalPlan(ppd, max(1, read - ppd + 1), max(1, read), read, true, read >= _total);
  }
  if (read >= _total) return PersonalPlan(ppd, _total, _total, read, false, true);
  return PersonalPlan(ppd, read + 1, min(_total, read + ppd), read, false, false);
}

/// «أنهيت وردي»: يتقدّم بعدد [pages] (افتراضياً ورد اليوم كاملاً؛ ١ في «يوم صعب»).
Future<int> markPersonalDone(SharedPreferences p, String today, {int? pages}) async {
  final pl = personalPlan(p, today);
  if (pl == null || pl.doneToday || pl.finished) return 0;
  final to = pages == null ? pl.to : min(_total, pl.from + pages - 1);
  await p.setInt('pw_page', to);
  await p.setString('pw_today', '$today|${pl.from}|$to');
  final l = [...(p.getStringList('pw_done') ?? const <String>[])];
  if (!l.contains(today)) l.add(today);
  await p.setStringList('pw_done', l);
  await completeLinkedTasks(p); // مهمة «وردي» إن وُجدت
  return to - pl.from + 1;
}

/// قراءة إضافية بعد إنهاء ورد اليوم: يتقدّم حتى [to]، فيبدأ ورد الغد بعدها.
Future<int> markPersonalExtra(SharedPreferences p, String today, int to) async {
  final pl = personalPlan(p, today);
  if (pl == null || !pl.doneToday || to <= pl.read) return 0;
  final end = min(_total, to);
  final added = end - pl.read;
  await p.setInt('pw_page', end);
  await p.setString('pw_today', '$today|${pl.from}|$end'); // ما قرأه اليوم كله
  return added;
}

/// بدء ورد أو تغيير عدد الصفحات. يبدأ ختمة جديدة فقط إذا لم يكن هناك ورد أو انتهت الختمة.
Future<void> setPersonalPpd(SharedPreferences p, String today, int? v) async {
  if (v == null) {
    await p.remove('pw_ppd');
    await p.remove('pw_page');
    await p.remove('pw_today');
    return;
  }
  final old = personalPlan(p, today);
  if (old == null || (old.finished && !old.doneToday)) {
    await p.setInt('pw_page', 0);
    await p.setString('pw_start', today);
    await p.remove('pw_today');
  } else {
    await p.setInt('pw_page', _readPages(p, today, old.ppd)); // يثبّت التقدّم قبل تغيير العدد
  }
  await p.setInt('pw_ppd', v);
}

import 'package:hijri/hijri_calendar.dart';

/// مناسبة عبادة قادمة: صيام الاثنين والخميس، الأيام البيض، عشر ذي الحجة.
class SeasonEvent {
  final DateTime date; // يوم المناسبة نفسه
  final String title, body, task;
  const SeasonEvent(this.date, this.title, this.body, this.task);
}

/// يوم يصح فيه صيام التطوع: ليس رمضان ولا العيدين ولا أيام التشريق.
bool voluntaryFastDay(int hMonth, int hDay) =>
    hMonth != 9 && !(hMonth == 10 && hDay == 1) && !(hMonth == 12 && hDay >= 10 && hDay <= 13);

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// المناسبات في الأيام القادمة (بالتقويم الهجري أم القرى).
List<SeasonEvent> upcomingSeasons({int days = 60, DateTime? from}) {
  final start = _day(from ?? DateTime.now());
  final out = <SeasonEvent>[];
  for (var i = 1; i <= days; i++) {
    final d = start.add(Duration(days: i));
    HijriCalendar h;
    try {
      h = HijriCalendar.fromDate(d);
    } catch (_) {
      continue;
    }
    // لا صيام تطوع في رمضان، ولا في العيدين وأيام التشريق
    final canFast = voluntaryFastDay(h.hMonth, h.hDay);
    if (h.hDay == 13 && canFast) {
      out.add(SeasonEvent(d, 'الأيام البيض', 'غداً تبدأ الأيام البيض (١٣ و١٤ و١٥)، ويُسن صيامها.',
          'صيام الأيام البيض'));
    }
    if (h.hMonth == 12 && h.hDay == 1) {
      out.add(SeasonEvent(d, 'عشر ذي الحجة', 'غداً تبدأ عشر ذي الحجة، أفضل أيام الدنيا.',
          'اغتنام عشر ذي الحجة'));
    }
    if (d.weekday == DateTime.monday && canFast) {
      out.add(SeasonEvent(d, 'صيام الاثنين', 'غداً الاثنين، ويُسن صيامه.', 'صيام الاثنين'));
    }
    if (d.weekday == DateTime.thursday && canFast) {
      out.add(SeasonEvent(d, 'صيام الخميس', 'غداً الخميس، ويُسن صيامه.', 'صيام الخميس'));
    }
  }
  return out;
}

/// مناسبات الغد فقط.
List<SeasonEvent> tomorrowSeasons() {
  final t = _day(DateTime.now()).add(const Duration(days: 1));
  return upcomingSeasons(days: 1).where((e) => e.date == t).toList();
}

String hijriToday() {
  try {
    final h = HijriCalendar.now();
    return '${h.hDay}/${h.hMonth}/${h.hYear}';
  } catch (_) {
    return '';
  }
}

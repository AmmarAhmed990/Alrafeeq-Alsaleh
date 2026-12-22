import 'dart:math';

import 'i18n.dart';

const motto = 'أحب الأعمال إلى الله أدومها وإن قلّ';

const _digits = '٠١٢٣٤٥٦٧٨٩';

/// أرقام عربية (٠١٢٣٤٥٦٧٨٩)
String arNum(num n) => isEn
    ? n.toString()
    : n.toString().replaceAllMapped(RegExp(r'\d'), (m) => _digits[int.parse(m[0]!)]);

/// يحوّل أرقام نص جاهز (مثل الوقت) إلى ٠-٩ في الواجهة العربية.
String arText(String s) => isEn ? s : s.replaceAllMapped(RegExp(r'\d'), (m) => _digits[int.parse(m[0]!)]);

String pad2(int n) => n.toString().padLeft(2, '0');

String dateKey(DateTime d) => '${d.year}-${pad2(d.month)}-${pad2(d.day)}';

DateTime parseKey(String k) {
  final p = k.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

int dayDiff(String a, String b) {
  final x = parseKey(a), y = parseKey(b);
  return DateTime.utc(y.year, y.month, y.day)
      .difference(DateTime.utc(x.year, x.month, x.day))
      .inDays;
}

String addDays(String k, int n) {
  final d = parseKey(k);
  return dateKey(DateTime(d.year, d.month, d.day + n));
}

String pagesWord(int n) => isEn
    ? (n == 1 ? 'page' : 'pages')
    : n == 1
    ? 'صفحة'
    : n == 2
        ? 'صفحتان'
        : (n >= 3 && n <= 10)
            ? 'صفحات'
            : 'صفحة';

const _weekdays = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
const _months = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
];

String longDate(String k) {
  final d = parseKey(k);
  if (isEn) return '${tr(_weekdays[d.weekday - 1])}, ${tr(_months[d.month - 1])} ${d.day}';
  return '${_weekdays[d.weekday - 1]} ${arNum(d.day)} ${_months[d.month - 1]}';
}

String clip(String s, int n) => s.length > n ? s.substring(0, n) : s;

String newCode() {
  const a = 'abcdefghjkmnpqrstuvwxyz23456789';
  final r = Random.secure();
  return List.generate(8, (_) => a[r.nextInt(a.length)]).join();
}

/// يقبل رابط القروب أو الرمز نفسه ويرجع الرمز، أو null إذا كان غير صحيح.
String? parseCode(String raw) {
  final t = raw.trim();
  final m = RegExp(r'[?&]g=([a-z0-9]+)', caseSensitive: false).firstMatch(t);
  final code = (m != null ? m.group(1)! : t).toLowerCase();
  return RegExp(r'^[a-z0-9]{6,20}$').hasMatch(code) ? code : null;
}

enum PlanState { before, active, finished }

class Plan {
  final int ppd, total, days, idx, from, to;
  final PlanState state;
  const Plan(this.ppd, this.total, this.days, this.idx, this.from, this.to, this.state);
}

Plan? planFor(Map<String, dynamic>? g, String today) {
  if (g == null) return null;
  final start = g['startDate'];
  if (start is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(start)) return null;
  final ppd = max(1, ((g['pagesPerDay'] as num?) ?? 1).toInt());
  final total = ((g['totalPages'] as num?) ?? 604).toInt();
  final days = (total / ppd).ceil();
  final idx = dayDiff(start, today);
  final state = idx < 0
      ? PlanState.before
      : idx >= days
          ? PlanState.finished
          : PlanState.active;
  return Plan(ppd, total, days, idx, idx * ppd + 1, min(total, (idx + 1) * ppd), state);
}

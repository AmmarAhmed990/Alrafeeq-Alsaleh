import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';
import 'i18n.dart';
import 'notifier.dart';
import 'responsive.dart';
import 'widgets.dart';

// ---------- المواعيد (prefs 'events') ----------
// [{"id": 1, "t": "اختبار الفقه", "k": "exam|task|appt", "date": "2026-12-20", "r": "none|day|before", "h": 8, "m": 0}]

const eventKinds = ['task', 'exam', 'appt'];
const eventKindNames = {'task': 'مهمة', 'exam': 'اختبار', 'appt': 'موعد'};
const eventKindIcons = {'task': Icons.task_alt, 'exam': Icons.school_outlined, 'appt': Icons.event_outlined};

List<Map<String, dynamic>> loadEvents(SharedPreferences p) {
  try {
    final raw = p.getString('events');
    if (raw == null) return [];
    return [for (final e in jsonDecode(raw) as List) Map<String, dynamic>.from(e as Map)];
  } catch (_) {
    return [];
  }
}

Future<void> saveEvents(SharedPreferences p, List<Map<String, dynamic>> l) async {
  l.sort((a, b) => '${a['date']}'.compareTo('${b['date']}'));
  await p.setString('events', jsonEncode(l));
  await Notifier.apply(p);
}

/// المواعيد القادمة (اليوم فما بعد) مرتبة بالتاريخ.
List<Map<String, dynamic>> upcomingEvents(SharedPreferences p) {
  final today = dateKey(DateTime.now());
  return loadEvents(p).where((e) => '${e['date']}'.compareTo(today) >= 0).toList()
    ..sort((a, b) => '${a['date']}'.compareTo('${b['date']}'));
}

/// «اليوم» أو «غداً» أو «بعد ٣ أيام».
String daysUntilText(String date) {
  final n = dayDiff(dateKey(DateTime.now()), date);
  if (n <= 0) return tr('اليوم');
  if (n == 1) return tr('غداً');
  if (n == 2) return tr('بعد يومين');
  if (n <= 10) return trf('بعد {0} أيام', [arNum(n)]);
  return trf('بعد {0} يوماً', [arNum(n)]);
}

// ---------- المواسم في يوم معيّن ----------

class DaySeason {
  final String title;
  final bool major; // يظهر كنقطة في التقويم
  const DaySeason(this.title, {this.major = true});
}

HijriCalendar? hijriOf(DateTime d) {
  try {
    return HijriCalendar.fromDate(d);
  } catch (_) {
    return null;
  }
}

List<DaySeason> seasonsOn(DateTime d) {
  final h = hijriOf(d);
  if (h == null) return const [];
  final out = <DaySeason>[];
  final m = h.hMonth, day = h.hDay;
  final eid = (m == 10 && day == 1) || (m == 12 && day >= 10 && day <= 13);
  if (m == 9) out.add(DaySeason(day == 1 ? 'أول رمضان' : 'رمضان'));
  if (m == 10 && day == 1) out.add(const DaySeason('عيد الفطر'));
  if (m == 12 && day == 10) out.add(const DaySeason('عيد الأضحى'));
  if (m == 12 && day >= 1 && day <= 8) out.add(const DaySeason('عشر ذي الحجة'));
  if (m == 12 && day == 9) out.add(const DaySeason('يوم عرفة'));
  if (m == 1 && day == 10) out.add(const DaySeason('عاشوراء'));
  if (day >= 13 && day <= 15 && !eid && m != 9) out.add(const DaySeason('الأيام البيض'));
  if (!eid && m != 9) {
    if (d.weekday == DateTime.monday) out.add(const DaySeason('صيام الاثنين', major: false));
    if (d.weekday == DateTime.thursday) out.add(const DaySeason('صيام الخميس', major: false));
  }
  return out;
}

const gregorianMonths = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];
const hijriMonths = [
  'محرم', 'صفر', 'ربيع الأول', 'ربيع الآخر', 'جمادى الأولى', 'جمادى الآخرة',
  'رجب', 'شعبان', 'رمضان', 'شوال', 'ذو القعدة', 'ذو الحجة',
];
const _weekdays = ['أحد', 'اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت'];

// ---------- صفحة التقويم ----------

class CalendarScreen extends StatefulWidget {
  final SharedPreferences prefs;
  final bool addOnOpen; // يفتح نافذة «موعد جديد» مباشرة
  const CalendarScreen({super.key, required this.prefs, this.addOnOpen = false});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime month; // أول يوم في الشهر المعروض
  late DateTime selected;
  List<Map<String, dynamic>> events = [];

  SharedPreferences get p => widget.prefs;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    month = DateTime(n.year, n.month);
    selected = DateTime(n.year, n.month, n.day);
    events = loadEvents(p);
    if (widget.addOnOpen) WidgetsBinding.instance.addPostFrameCallback((_) => _edit());
  }

  List<Map<String, dynamic>> _on(DateTime d) => events.where((e) => e['date'] == dateKey(d)).toList();

  Future<void> _save() async {
    await saveEvents(p, events);
    if (mounted) setState(() {});
  }

  /// نطاق الأشهر الهجرية للشهر الميلادي المعروض، مثل «جمادى الآخرة – رجب ١٤٤٨».
  String _hijriRange() {
    final a = hijriOf(month), b = hijriOf(DateTime(month.year, month.month + 1, 0));
    if (a == null || b == null) return '';
    final first = tr(hijriMonths[a.hMonth - 1]), last = tr(hijriMonths[b.hMonth - 1]);
    return a.hMonth == b.hMonth
        ? '$first ${arNum(a.hYear)}'
        : a.hYear == b.hYear
            ? '$first – $last ${arNum(b.hYear)}'
            : '$first ${arNum(a.hYear)} – $last ${arNum(b.hYear)}';
  }

  Future<void> _edit({Map<String, dynamic>? e}) async {
    final c = TextEditingController(text: e == null ? '' : '${e['t']}');
    var kind = '${e?['k'] ?? 'exam'}';
    var remind = '${e?['r'] ?? 'day'}';
    var date = e == null ? selected : parseKey('${e['date']}');
    var time = TimeOfDay(hour: (e?['h'] as int?) ?? 8, minute: (e?['m'] as int?) ?? 0);
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: cardColor(context),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(e == null ? tr('موعد جديد') : tr('تعديل الموعد'), style: Theme.of(ctx).textTheme.titleMedium),
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              for (final k in eventKinds)
                ChoiceChip(
                  avatar: Icon(eventKindIcons[k], size: 18),
                  label: Text(tr(eventKindNames[k]!)),
                  selected: kind == k,
                  onSelected: (_) => set(() => kind = k),
                ),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: c,
              autofocus: e == null,
              maxLength: 80,
              decoration: InputDecoration(hintText: tr('مثلاً: اختبار الفقه'), counterText: ''),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                final d = await showDatePicker(
                  context: ctx,
                  initialDate: date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2040),
                );
                if (d != null) set(() => date = d);
              },
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text(_dateLabel(date)),
            ),
            const SizedBox(height: 12),
            Text(tr('التذكير'), style: Theme.of(ctx).textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final r in const ['none', 'day', 'before'])
                ChoiceChip(
                  label: Text(tr(const {'none': 'بلا تذكير', 'day': 'يوم الموعد', 'before': 'قبله بيوم'}[r]!)),
                  selected: remind == r,
                  onSelected: (_) => set(() => remind = r),
                ),
            ]),
            if (remind != 'none')
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () async {
                    final t = await showTimePicker(context: ctx, initialTime: time);
                    if (t != null) set(() => time = t);
                  },
                  icon: const Icon(Icons.schedule),
                  label: Text(trf('الوقت: {0}', [time.format(ctx)])),
                ),
              ),
            if (remind != 'none')
              Text(tr('التذكير يصل في تطبيق أندرويد فقط.'),
                  style: Theme.of(ctx).textTheme.bodySmall),
            const SizedBox(height: 12),
            Row(children: [
              if (e != null)
                TextButton.icon(
                  onPressed: () {
                    events.removeWhere((x) => x['id'] == e['id']);
                    Navigator.of(ctx).pop(true);
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: Text(tr('حذف')),
                ),
              const Spacer(),
              FilledButton(
                onPressed: () {
                  final t = clip(c.text.trim(), 80);
                  if (t.isEmpty) return;
                  final item = {
                    'id': e?['id'] ?? DateTime.now().microsecondsSinceEpoch,
                    't': t,
                    'k': kind,
                    'date': dateKey(date),
                    'r': remind,
                    'h': time.hour,
                    'm': time.minute,
                  };
                  events.removeWhere((x) => x['id'] == item['id']);
                  events.add(item);
                  Navigator.of(ctx).pop(true);
                },
                child: Text(tr('حفظ')),
              ),
            ]),
          ]),
        ),
      ),
    );
    c.dispose();
    if (ok == true) {
      selected = date;
      month = DateTime(date.year, date.month);
      await _save();
    }
  }

  String _dateLabel(DateTime d) {
    final h = hijriOf(d);
    final g = '${arNum(d.day)} ${tr(gregorianMonths[d.month - 1])} ${arNum(d.year)}';
    return h == null ? g : '$g · ${arNum(h.hDay)} ${tr(hijriMonths[h.hMonth - 1])}';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final first = month;
    final daysIn = DateTime(month.year, month.month + 1, 0).day;
    final lead = first.weekday % 7; // الأحد أول الأسبوع
    final today = DateTime.now();
    final next = upcomingEvents(p);
    final dayEvents = _on(selected);
    final daySeasons = seasonsOn(selected);

    return Scaffold(
      appBar: AppBar(title: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.calendar_month_outlined), SizedBox(width: 8), Text(tr('التقويم'))])),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: Text(tr('موعد جديد')),
      ),
      body: PageColumn(children: [
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconButton(
                tooltip: tr('الشهر السابق'),
                onPressed: () => setState(() => month = DateTime(month.year, month.month - 1)),
                icon: const Icon(Icons.chevron_right),
              ),
              Expanded(
                child: Column(children: [
                  Text('${tr(gregorianMonths[month.month - 1])} ${arNum(month.year)}', style: tt.titleMedium),
                  Text(_hijriRange(), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                ]),
              ),
              IconButton(
                tooltip: tr('الشهر التالي'),
                onPressed: () => setState(() => month = DateTime(month.year, month.month + 1)),
                icon: const Icon(Icons.chevron_left),
              ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              for (final w in _weekdays)
                Expanded(
                  child: Text(tr(w),
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                ),
            ]),
            const SizedBox(height: 4),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 0.82,
              children: [
                for (var i = 0; i < lead; i++) const SizedBox(),
                for (var day = 1; day <= daysIn; day++) _cell(DateTime(month.year, month.month, day), today),
              ],
            ),
          ]),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(_dateLabel(selected), style: tt.titleMedium),
            const SizedBox(height: 8),
            for (final s in daySeasons)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(Icons.star_outline, color: cs.secondary),
                title: Text(tr(s.title)),
              ),
            for (final e in dayEvents)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(eventKindIcons['${e['k']}'] ?? Icons.event, color: cs.primary),
                title: Text('${e['t']}'),
                subtitle: Text(tr(eventKindNames['${e['k']}'] ?? 'موعد')),
                trailing: const Icon(Icons.edit_outlined, size: 20),
                onTap: () => _edit(e: e),
              ),
            if (daySeasons.isEmpty && dayEvents.isEmpty)
              Text(tr('لا شيء في هذا اليوم. اضغط «موعد جديد» لإضافة مهمة أو اختبار.'),
                  style: TextStyle(color: cs.onSurfaceVariant)),
          ]),
        ),
        if (next.isNotEmpty)
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(tr('المواعيد القادمة'), style: tt.titleMedium),
              const SizedBox(height: 4),
              for (final e in next.take(10))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(eventKindIcons['${e['k']}'] ?? Icons.event, color: cs.primary),
                  title: Text('${e['t']}'),
                  subtitle: Text('${_dateLabel(parseKey('${e['date']}'))} · ${daysUntilText('${e['date']}')}'),
                  onTap: () => setState(() {
                    selected = parseKey('${e['date']}');
                    month = DateTime(selected.year, selected.month);
                  }),
                ),
            ]),
          ),
        const SizedBox(height: 72),
      ]),
    );
  }

  Widget _cell(DateTime d, DateTime today) {
    final cs = Theme.of(context).colorScheme;
    final isToday = d.year == today.year && d.month == today.month && d.day == today.day;
    final isSel = d == selected;
    final h = hijriOf(d);
    final mine = _on(d).isNotEmpty;
    final season = seasonsOn(d).any((s) => s.major);
    final ramadan = h?.hMonth == 9;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => selected = d),
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: isSel
              ? cs.primary
              : ramadan
                  ? cs.secondaryContainer.withOpacity(0.5)
                  : null,
          borderRadius: BorderRadius.circular(12),
          border: isToday && !isSel ? Border.all(color: cs.primary, width: 1.5) : null,
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(arNum(d.day),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: isSel ? cs.onPrimary : cs.onSurface,
              )),
          if (h != null)
            Text(arNum(h.hDay),
                style: TextStyle(fontSize: 10, color: isSel ? cs.onPrimary.withOpacity(0.8) : cs.onSurfaceVariant)),
          const SizedBox(height: 2),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (mine) _dot(isSel ? cs.onPrimary : cs.primary),
            if (season) _dot(isSel ? cs.onPrimary : cs.secondary),
          ]),
        ]),
      ),
    );
  }

  Widget _dot(Color c) => Container(
        width: 5,
        height: 5,
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      );
}

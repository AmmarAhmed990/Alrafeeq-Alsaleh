import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ayat_data.dart';
import 'data.dart';
import 'hadith_data.dart';
import 'i18n.dart';
import 'responsive.dart';
import 'share_card.dart';
import 'shimmer.dart';
import 'surahs.dart';
import 'tafsir.dart';
import 'widgets.dart';

// ---------- سجل القراءة ----------
// pages_log: {"2026-12-06": 4, ...} عدد الصفحات المقروءة في كل يوم (ورد شخصي أو جماعي).

Map<String, int> pagesLog(SharedPreferences p) {
  try {
    final raw = p.getString('pages_log');
    if (raw == null) return {};
    return (jsonDecode(raw) as Map).map((k, v) => MapEntry('$k', (v as num).toInt()));
  } catch (_) {
    return {};
  }
}

/// يسجّل قراءة اليوم. يحتفظ بأكبر عدد صفحات سُجّل لليوم نفسه.
Future<void> logPages(SharedPreferences p, int pages, {String? day}) async {
  final m = pagesLog(p);
  final k = day ?? dateKey(DateTime.now());
  if ((m[k] ?? 0) < pages) m[k] = pages;
  await p.setString('pages_log', jsonEncode(m));
}

/// كل الأيام التي قرأ فيها المستخدم (السجل + أيام الورد الشخصي القديمة).
Set<String> readDays(SharedPreferences p) =>
    {...pagesLog(p).keys, ...(p.getStringList('pw_done') ?? const <String>[])};

// ---------- إتمام الأذكار ----------

Future<void> logAdhkarDone(String categoryId) async {
  final p = await SharedPreferences.getInstance();
  final k = 'ad_done_$categoryId';
  final l = p.getStringList(k) ?? <String>[];
  final today = dateKey(DateTime.now());
  if (!l.contains(today)) {
    l.add(today);
    // نحتفظ بآخر ٦٠ يوماً فقط
    l.sort();
    await p.setStringList(k, l.length > 60 ? l.sublist(l.length - 60) : l);
  }
}

// ---------- خريطة الأيام ----------

class YearHeatmap extends StatelessWidget {
  final SharedPreferences prefs;
  const YearHeatmap({super.key, required this.prefs});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final days = readDays(prefs);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // أسابيع تبدأ بالسبت، من الأحدث إلى الأقدم
    final weeks = isWide(context) ? 52 : 26;
    final startOfWeek = today.subtract(Duration(days: (today.weekday + 1) % 7));
    final yearCount = days.where((d) => d.startsWith('${now.year}-')).length;
    const cell = 13.0, gap = 3.0;

    Widget col(int w) {
      final ws = startOfWeek.subtract(Duration(days: 7 * w));
      return Padding(
        padding: const EdgeInsets.only(left: gap),
        child: Column(children: [
          for (var i = 0; i < 7; i++)
            Builder(builder: (_) {
              final d = ws.add(Duration(days: i));
              final future = d.isAfter(today);
              final on = days.contains(dateKey(d));
              return Container(
                width: cell,
                height: cell,
                margin: const EdgeInsets.only(bottom: gap),
                decoration: BoxDecoration(
                  color: future
                      ? Colors.transparent
                      : on
                          ? cs.primary
                          : cs.primaryContainer.withOpacity(0.55),
                  borderRadius: BorderRadius.circular(3),
                ),
              );
            }),
        ]),
      );
    }

    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(tr('خريطة استمرارك'), style: tt.titleMedium)),
          Text(trf('{0} يوماً هذه السنة', [arNum(yearCount)]),
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
        ]),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [for (var w = 0; w < weeks; w++) col(w)]),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Container(width: 12, height: 12, decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 6),
          Text(tr('يوم قرأت فيه'), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
        ]),
      ]),
    );
  }
}

// ---------- ملخص الأسبوع (يوم الجمعة) ----------

class WeeklySummaryCard extends StatelessWidget {
  final SharedPreferences prefs;
  const WeeklySummaryCard({super.key, required this.prefs});

  static bool get show => DateTime.now().weekday == DateTime.friday;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final today = dateKey(DateTime.now());
    final week = {for (var i = 0; i < 7; i++) addDays(today, -i)};
    final log = pagesLog(prefs);
    var pages = 0;
    for (final d in week) {
      pages += log[d] ?? 0;
    }
    final days = readDays(prefs).where(week.contains).length;
    int adhkar(String id) => (prefs.getStringList('ad_done_$id') ?? const <String>[]).where(week.contains).length;
    final am = adhkar('morning'), pm = adhkar('evening');

    Widget stat(IconData icon, String value, String label) => Expanded(
          child: Column(children: [
            Icon(icon, color: cs.secondary),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
          ]),
        );

    return LiftTile(
      color: cs.secondaryContainer,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('ملخص أسبوعك'),
            style: GoogleFonts.amiri(fontSize: 22, fontWeight: FontWeight.bold, color: cs.onSecondaryContainer)),
        Text(
          pages > 0
              ? trf('قرأت هذا الأسبوع {0} صفحة، وأنهيت أذكار الصباح {1} مرات.', [arNum(pages), arNum(am)])
              : tr('أسبوع جديد يبدأ. صفحة واحدة اليوم بداية جميلة.'),
          style: tt.bodyMedium?.copyWith(color: cs.onSecondaryContainer),
        ),
        const SizedBox(height: 14),
        Row(children: [
          stat(Icons.auto_stories_outlined, arNum(pages), tr('صفحة')),
          stat(Icons.event_available_outlined, arNum(days), tr('أيام قراءة')),
          stat(Icons.wb_sunny_outlined, arNum(am), tr('أذكار الصباح')),
          stat(Icons.nights_stay_outlined, arNum(pm), tr('أذكار المساء')),
        ]),
      ]),
    );
  }
}

// ---------- آية اليوم ----------

class AyahOfDayCard extends StatefulWidget {
  const AyahOfDayCard({super.key});

  @override
  State<AyahOfDayCard> createState() => _AyahOfDayCardState();
}

class _AyahOfDayCardState extends State<AyahOfDayCard> {
  late final (int, int, String) a = ayah;
  late final Future<String> tafsir = fetchTafsir(a.$1, a.$2); // التفسير يظهر مباشرة تحت الآية

  (int, int, String) get ayah {
    final n = DateTime.now();
    final day = DateTime(n.year, n.month, n.day).difference(DateTime(2024)).inDays;
    return ayatOfDay[day % ayatOfDay.length];
  }

  String _ref((int, int, String) a) =>
      trf('{0} · الآية {1}', [trf('سورة {0}', [surahName(a.$1 - 1, surahNames[a.$1 - 1])]), arNum(a.$2)]);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.auto_awesome, color: cs.secondary, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(tr('آية اليوم'), style: Theme.of(context).textTheme.titleMedium)),
          IconButton(
            tooltip: tr('مشاركة كصورة'),
            onPressed: () => showShareCard(context,
                title: tr('آية اليوم'), text: a.$3, reference: _ref(a), quran: true),
            icon: const Icon(Icons.share_outlined),
          ),
        ]),
        const SizedBox(height: 6),
        Text(
          '﴿${a.$3}﴾',
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: GoogleFonts.amiriQuran(fontSize: 22, height: 2.0, color: cs.onSurface),
        ),
        Text(_ref(a), textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
        const SizedBox(height: 14),
        _ExplainBox(
          title: tr('التفسير الميسر'),
          child: FutureBuilder<String>(
            future: tafsir,
            builder: (_, s) {
              if (s.connectionState != ConnectionState.done) return const SkeletonLines(lines: 3);
              if (s.hasError || (s.data ?? '').isEmpty) {
                return Text(tr('تعذّر تحميل التفسير. تأكد من الاتصال بالإنترنت.'));
              }
              return Text(s.data!,
                  textDirection: TextDirection.rtl,
                  style: GoogleFonts.amiri(fontSize: 16.5, height: 1.9, color: cs.onSurface));
            },
          ),
        ),
      ]),
    );
  }
}

/// صندوق الشرح تحت الآية أو الحديث.
class _ExplainBox extends StatelessWidget {
  final String title;
  final Widget child;
  const _ExplainBox({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withOpacity(0.45),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.menu_book_outlined, size: 16, color: cs.primary),
          const SizedBox(width: 6),
          Text(title, style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700, fontSize: 13)),
        ]),
        const SizedBox(height: 6),
        child,
      ]),
    );
  }
}

/// «حديث اليوم»: حديث قصير صحيح مع مصدره، يتغير كل يوم.
class HadithOfDayCard extends StatelessWidget {
  const HadithOfDayCard({super.key});

  static int get _index {
    final n = DateTime.now();
    final day = DateTime(n.year, n.month, n.day).difference(DateTime(2024)).inDays;
    return (day * 7 + 3) % hadithOfDay.length;
  }

  static (String, String) get today => hadithOfDay[_index];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final h = today;
    final meaning = _index < hadithMeanings.length ? hadithMeanings[_index] : '';
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.format_quote_rounded, color: cs.secondary, size: 22),
          const SizedBox(width: 8),
          Expanded(child: Text(tr('حديث اليوم'), style: Theme.of(context).textTheme.titleMedium)),
          IconButton(
            tooltip: tr('مشاركة كصورة'),
            onPressed: () => showShareCard(context,
                title: tr('قال رسول الله ﷺ'), text: h.$1, reference: h.$2, quran: false),
            icon: const Icon(Icons.share_outlined),
          ),
        ]),
        Text(tr('قال رسول الله ﷺ:'), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
        const SizedBox(height: 6),
        Text(
          '«${h.$1}»',
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: GoogleFonts.amiri(fontSize: 20, height: 1.9, color: cs.onSurface),
        ),
        const SizedBox(height: 4),
        Text(h.$2, textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
        if (meaning.isNotEmpty) ...[
          const SizedBox(height: 14),
          _ExplainBox(
            title: tr('معنى الحديث'),
            child: Text(meaning,
                textDirection: TextDirection.rtl,
                style: GoogleFonts.amiri(fontSize: 16.5, height: 1.9, color: cs.onSurface)),
          ),
        ],
      ]),
    );
  }
}

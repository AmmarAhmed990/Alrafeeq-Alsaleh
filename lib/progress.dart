import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ayat_data.dart';
import 'daily_tasks.dart';
import 'data.dart';
import 'content.dart';
import 'screens/hadith_screen.dart';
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
  await completeLinkedTasks(p); // مهمة هذه الأذكار تُعلَّم منجزة، فلا يصل تذكير بها
}

// ---------- خريطة الأيام ----------

/// خريطة الاستمرار: للورد الشخصي في الرئيسية، وللمجموعة في صفحتها (يوم أنهى فيه كل الأعضاء).
class YearHeatmap extends StatelessWidget {
  final Set<String> days;
  final String title, legend;
  YearHeatmap({super.key, required SharedPreferences prefs})
      : days = readDays(prefs),
        title = 'خريطة استمرارك',
        legend = 'يوم قرأت فيه';
  const YearHeatmap.group({super.key, required this.days})
      : title = 'خريطة استمرار المجموعة',
        legend = 'يوم أنهى فيه الجميع وردهم';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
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
                  borderRadius: BorderRadius.circular(4),
                ),
              );
            }),
        ]),
      );
    }

    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(tr(title), style: tt.titleMedium)),
          Text(trf('{0} يوماً هذه السنة', [arNum(yearCount)]),
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
        ]),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [for (var w = 0; w < weeks; w++) col(w)]),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Container(width: 12, height: 12, decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(4))),
          const SizedBox(width: 8),
          Text(tr(legend), style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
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
            Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500)),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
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
        const SizedBox(height: 16),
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
          Icon(Icons.menu_book_outlined, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(tr('آية اليوم'), style: Theme.of(context).textTheme.titleMedium)),
          IconButton(
            tooltip: tr('مشاركة كصورة'),
            onPressed: () => showShareCard(context,
                title: tr('آية اليوم'), text: a.$3, reference: _ref(a), quran: true),
            icon: const Icon(Icons.share_outlined),
          ),
        ]),
        const SizedBox(height: 8),
        Text(
          '﴿${a.$3}﴾',
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: GoogleFonts.amiriQuran(fontSize: 22, height: 2.0, color: cs.onSurface),
        ),
        Text(_ref(a), textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
        const SizedBox(height: 16),
        if (isEn) ...[
          _ExplainBox(
            title: tr('ترجمة المعنى'),
            child: AyahMeaningView(surah: a.$1, ayah: a.$2, en: true),
          ),
          const SizedBox(height: 12),
        ],
        _ExplainBox(
          title: tr('التفسير الميسر'),
          child: AyahMeaningView(surah: a.$1, ayah: a.$2, en: false),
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
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withOpacity(0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text(title, style: TextStyle(color: cs.primary, fontWeight: FontWeight.w500, fontSize: 13)),
        ]),
        const SizedBox(height: 8),
        child,
      ]),
    );
  }
}

/// «حديث اليوم»: حديث قصير من الصحيحين مع شرحه، يتغير كل يوم. والضغط على «الفوائد والمراجع» يفتحه كاملاً.
class HadithOfDayCard extends StatefulWidget {
  const HadithOfDayCard({super.key});

  @override
  State<HadithOfDayCard> createState() => _HadithOfDayCardState();
}

class _HadithOfDayCardState extends State<HadithOfDayCard> {
  late final Future<Hadith> future = hadithOfDay(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return FutureBuilder<Hadith>(
      future: future,
      builder: (context, s) {
        if (s.hasError) return const SizedBox.shrink();
        final h = s.data;
        return Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Icons.format_quote_rounded, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(tr('حديث اليوم'), style: Theme.of(context).textTheme.titleMedium)),
              IconButton(
                tooltip: tr('مشاركة كصورة'),
                onPressed: h == null ? null : () => shareHadith(context, h),
                icon: const Icon(Icons.share_outlined),
              ),
            ]),
            const SizedBox(height: 8),
            if (h == null)
              const SkeletonLines(lines: 6)
            else ...[
              Text(
                h.text(false),
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: GoogleFonts.amiri(fontSize: 20, height: 1.9, color: cs.onSurface),
              ),
              if (isEn) ...[
                const SizedBox(height: 12),
                Text(h.text(true), style: englishText(cs.onSurface)),
              ],
              const SizedBox(height: 4),
              Text(h.takhrij(isEn),
                  textAlign: isEn ? TextAlign.start : TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
              const SizedBox(height: 16),
              _ExplainBox(
                title: tr('الشرح'),
                child: Text(h.explanation(isEn),
                    style: isEn
                        ? englishText(cs.onSurface, size: 16)
                        : GoogleFonts.amiri(fontSize: 16, height: 1.9, color: cs.onSurface)),
              ),
              const SizedBox(height: 8),
              Wrap(alignment: WrapAlignment.spaceBetween, children: [
                TextButton(
                  onPressed: () => openHadith(context, [h.id], 0, title: 'حديث اليوم'),
                  child: Text(tr('الفوائد والمراجع')),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => const HadithTopicsScreen())),
                  child: Text(tr('كل الأحاديث')),
                ),
              ]),
            ],
          ]),
        );
      },
    );
  }
}

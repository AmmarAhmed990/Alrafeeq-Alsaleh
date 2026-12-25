import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'content.dart';
import 'data.dart';
import 'i18n.dart';
import 'quran_source.dart';
import 'screens/hadith_screen.dart';
import 'shimmer.dart';
import 'surahs.dart';
import 'tafsir.dart';
import 'widgets.dart';

/// تخفيف الهموم: لكل شعور آية وحديث مختاران مسبقاً.
/// النص يُعرض من ملفات التطبيق كما هو (المصحف، وموسوعة HadeethEnc)، ولا يكتبه النموذج أبداً.
class Feeling {
  final String id, label;
  final List<(int, int, int, int)> ayat; // السورة، من آية، إلى آية، الصفحة
  final List<int> hadiths; // أرقام HadeethEnc
  const Feeling(this.id, this.label, this.ayat, this.hadiths);
}

const feelings = [
  Feeling('worry', 'هم وقلق', [(94, 5, 6, 596), (13, 28, 28, 252)], [3701, 5141]),
  Feeling('sad', 'حزن', [(93, 3, 5, 596), (12, 86, 86, 245)], [3298, 3701]),
  Feeling('stress', 'ضغط دراسة أو عمل', [(20, 25, 26, 313), (94, 5, 6, 596)], [5493]),
  Feeling('money', 'ضيق رزق أو دين', [(11, 6, 6, 222), (65, 7, 7, 559)], [4721]),
  Feeling('guilt', 'ندم على ذنب', [(39, 53, 53, 464), (4, 110, 110, 96)], [4318, 4315]),
  Feeling('lonely', 'وحدة', [(2, 186, 186, 28), (93, 3, 5, 596)], [3636]),
  Feeling('fear', 'خوف', [(9, 51, 51, 195), (3, 173, 173, 72)], [5141]),
  Feeling('anger', 'غضب', [(3, 134, 134, 67), (41, 34, 34, 480)], [5351, 4709]),
  Feeling('sick', 'مرض', [(26, 80, 80, 370), (21, 83, 84, 329)], [5542, 3701]),
  Feeling('loss', 'فقد عزيز', [(2, 155, 157, 24)], [65772]),
  Feeling('wronged', 'ظلم', [(42, 43, 43, 487), (16, 127, 127, 281)], [8309]),
];

Feeling? feelingById(String? id) => feelings.where((f) => f.id == id).firstOrNull;

/// بطاقة تُحفظ مع المحادثة على الجهاز: {'k':'comfort','f':'worry','i':0} أو {'k':'help'}.
/// [turn] يزيد مع كل مرة فتتغير الآية والحديث.
Map<String, dynamic> comfortCard(Feeling f, int turn) => {'k': 'comfort', 'f': f.id, 'i': turn};
const helpCard = <String, dynamic>{'k': 'help'};

/// وصف للنموذج بما ظهر للمستخدم، بلا النص نفسه حتى لا يعيد كتابته.
Future<String> comfortForModel(Feeling f, int turn) async {
  final a = f.ayat[turn % f.ayat.length];
  final id = f.hadiths[turn % f.hadiths.length];
  var title = '';
  try {
    title = (await hadithIndex()).title(id, false);
  } catch (_) {}
  return 'A card is now shown to the user with the exact text of Quran ${a.$1}:${a.$2}${a.$3 > a.$2 ? '-${a.$3}' : ''} '
      'and an authentic hadith ($title) with its source. Do NOT quote, paraphrase or repeat any verse or hadith text yourself. '
      'Write 1-3 short warm sentences about what the user said, then ask whether they want help with a practical solution or just want to talk (use suggest_replies).';
}

final _crisis = [
  for (final w in const [
    'انتحر', 'انتحار', 'أقتل نفسي', 'اقتل روحي', 'أذبح نفسي', 'أنهي حياتي', 'أؤذي نفسي', 'اذي نفسي', //
    'أبغى أموت', 'أبي أموت', 'ودي أموت', 'أريد أن أموت', 'أتمنى الموت', 'أتمنى أموت', 'ما أبغى أعيش', 'ما ابي اعيش', //
    'لا أريد أن أعيش', 'عايز أموت', 'suicide', 'suicidal', 'kill myself', 'end my life', 'want to die', 'hurt myself', 'self harm', 'self-harm',
  ])
    plainText(w),
];

/// كلام قد يدل على إيذاء النفس: تظهر أرقام المساعدة فوراً، حتى بلا إنترنت أو قبل رد رفيق.
bool soundsLikeCrisis(String text) {
  final t = plainText(text);
  return _crisis.any(t.contains);
}

class ChatCard extends StatelessWidget {
  final Map<String, dynamic> card;
  final SharedPreferences prefs;
  const ChatCard({super.key, required this.card, required this.prefs});

  @override
  Widget build(BuildContext context) {
    if (card['k'] == 'help') return const _HelpCard();
    final f = feelingById('${card['f']}');
    if (f == null) return const SizedBox.shrink();
    final i = (card['i'] as num?)?.toInt() ?? 0;
    return _ComfortCard(ayah: f.ayat[i % f.ayat.length], hadith: f.hadiths[i % f.hadiths.length], prefs: prefs);
  }
}

class _ComfortCard extends StatefulWidget {
  final (int, int, int, int) ayah;
  final int hadith;
  final SharedPreferences prefs;
  const _ComfortCard({required this.ayah, required this.hadith, required this.prefs});

  @override
  State<_ComfortCard> createState() => _ComfortCardState();
}

class _ComfortCardState extends State<_ComfortCard> {
  late Future<(String, String, Hadith)> future = _load();

  Future<(String, String, Hadith)> _load() async {
    final (s, from, to, page) = widget.ayah;
    final h = hadithById(widget.hadith);
    final list = [
      for (final a in await QuranRepo(widget.prefs).page(page))
        if (a.sn == s && a.n >= from && a.n <= to) a,
    ];
    if (list.length != to - from + 1) throw 'ayah $s:$from not found';
    final meaning = !isEn
        ? ''
        : [for (final a in list) (await ayahMeaning(s, a.n, en: true)).text].join(' ');
    return ([for (final a in list) '${a.text} ﴿${_ar(a.n)}﴾'].join(' '), meaning, await h);
  }

  static String _ar(int n) => '$n'.split('').map((c) => '٠١٢٣٤٥٦٧٨٩'[int.parse(c)]).join();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (s, from, to, _) = widget.ayah;
    final small = TextStyle(fontSize: 13, color: cs.onSurfaceVariant);
    return Panel(
      child: FutureBuilder<(String, String, Hadith)>(
        future: future,
        builder: (context, snap) {
          if (snap.hasError) {
            return Column(children: [
              Text(tr('تعذّر التحميل. تأكد من الإنترنت.'), style: small),
              TextButton(onPressed: () => setState(() => future = _load()), child: Text(tr('إعادة المحاولة'))),
            ]);
          }
          if (!snap.hasData) return const SkeletonLines(lines: 6);
          final (ayah, meaning, h) = snap.data!;
          final range = to > from ? '${arNum(from)}-${arNum(to)}' : arNum(from);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(ayah,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.center,
                style: GoogleFonts.amiriQuran(fontSize: 22, height: 2.1, color: cs.onSurface)),
            if (meaning.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(meaning, textDirection: TextDirection.ltr, style: englishText(cs.onSurface, size: 16)),
              Text(meaningAuthor(true), textDirection: TextDirection.ltr, style: small),
            ],
            const SizedBox(height: 8),
            Text('${surahName(s - 1, surahNames[s - 1])} · $range', textAlign: TextAlign.center, style: small),
            Align(
              child: TextButton(onPressed: () => showTafsir(context, s, from), child: Text(tr('التفسير'))),
            ),
            const Divider(height: 24),
            Text(h.text(isEn),
                textDirection: isEn ? TextDirection.ltr : TextDirection.rtl,
                style: isEn
                    ? englishText(cs.onSurface, size: 16)
                    : GoogleFonts.amiri(fontSize: 18, height: 1.9, color: cs.onSurface)),
            const SizedBox(height: 8),
            Text('${h.takhrij(isEn)} · ${h.grade(isEn)} · HadeethEnc.com', style: small),
            Align(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => HadithScreen(ids: [h.id], index: 0, title: 'الحديث'),
                )),
                child: Text(tr('شرح الحديث')),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class _HelpCard extends StatelessWidget {
  const _HelpCard();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget call(String n, String label) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: () => launchUrl(Uri.parse('tel:$n')),
            icon: const Icon(Icons.call_outlined, size: 20),
            label: Text(label),
          ),
        );
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('أنت مهم، ولا يلزم أن تمر بهذا وحدك'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(tr('كلّم الآن شخصاً تثق به وابقَ قريباً منه. وإذا كنت في خطر فاتصل بالطوارئ فوراً. خارج السعودية، اتصل برقم الطوارئ في بلدك.'),
            style: TextStyle(height: 1.7, color: cs.onSurface)),
        const SizedBox(height: 8),
        call('997', tr('الإسعاف في السعودية: ٩٩٧')),
        call('937', tr('استشارة صحية على مدار الساعة: ٩٣٧')),
      ]),
    );
  }
}

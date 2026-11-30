import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../data.dart';
import '../quran_source.dart';
import '../surahs.dart';
import '../widgets.dart';

// ألوان القراءة: ورق بني فاتح هادئ وحبر بني غامق.
const _paper = Color(0xFFF1E4CC);
const _ink = Color(0xFF3E2C1C);
const _accent = Color(0xFF7A5A32);
const _band = Color(0xFFE4D2B0);

const _basmala = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ';

/// يشيل التشكيل والتطويل لمقارنة الكلمات.
String _plain(String s) =>
    s.replaceAll(RegExp(r'[ؐ-ًؚ-ٰٟۖ-ۭـ]'), '');

/// الآية الأولى في بعض المصادر تبدأ بالبسملة. نشيلها من النص ونعرضها سطر مستقل.
String _stripBasmala(String text) {
  final words = text.split(' ');
  if (words.length > 4 && _plain(words.first).startsWith('بسم')) {
    return words.sublist(4).join(' ');
  }
  return text;
}

int _surahNumber(QuranAyah a) {
  if (a.sn > 0) return a.sn;
  var best = 0, bestLen = 0;
  final plain = _plain(a.surah);
  for (var i = 0; i < surahNames.length; i++) {
    final nm = _plain(surahNames[i]);
    if (plain.contains(nm) && nm.length > bestLen) {
      best = i + 1;
      bestLen = nm.length;
    }
  }
  return best;
}

class ReaderScreen extends StatefulWidget {
  /// حدود الورد اليومي (داخل مجموعة). في القراءة الحرة تكون ١ إلى ٦٠٤.
  final int from, to;
  final int? initialPage;
  final bool alreadyDone;

  /// null = قراءة حرة بدون مجموعة (ما في زر «أنهيت وردي»).
  final Future<void> Function()? onMarkDone;
  final SharedPreferences prefs;
  const ReaderScreen({
    super.key,
    this.from = 1,
    this.to = 604,
    this.initialPage,
    this.alreadyDone = false,
    this.onMarkDone,
    required this.prefs,
  });

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late final QuranRepo repo = QuranRepo(widget.prefs);
  late int page = (widget.initialPage ?? widget.from).clamp(widget.from, widget.to);
  late double fontSize = widget.prefs.getDouble('qfont') ?? 26;
  late Future<List<QuranAyah>> future = repo.page(page);
  bool local = false;

  bool get free => widget.onMarkDone == null;

  @override
  void initState() {
    super.initState();
    widget.prefs.setInt('lastpage', page);
    repo.hasLocal().then((v) {
      if (mounted) setState(() => local = v);
    });
  }

  void _go(int n) {
    widget.prefs.setInt('lastpage', n);
    setState(() {
      page = n;
      future = repo.page(n);
    });
  }

  void _size(double d) {
    final v = (fontSize + d).clamp(18.0, 40.0);
    setState(() => fontSize = v);
    widget.prefs.setDouble('qfont', v);
  }

  Widget _body(List<QuranAyah> ayahs) {
    final textStyle = GoogleFonts.amiriQuran(fontSize: fontSize, height: 2.1, color: _ink);
    final markStyle = TextStyle(fontSize: fontSize * 0.7, color: _accent);

    final children = <Widget>[];
    var spans = <InlineSpan>[];

    void flush() {
      if (spans.isEmpty) return;
      children.add(Text.rich(
        TextSpan(children: spans, style: textStyle),
        textAlign: TextAlign.justify,
        textDirection: TextDirection.rtl,
      ));
      spans = <InlineSpan>[];
    }

    for (final a in ayahs) {
      var text = a.text;
      if (a.n == 1) {
        flush();
        final sn = _surahNumber(a);
        // ١) اسم السورة
        children.add(Container(
          margin: const EdgeInsets.only(top: 12, bottom: 4),
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _band,
            border: Border.all(color: _accent.withOpacity(0.5)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            a.surah,
            style: GoogleFonts.amiriQuran(
              fontSize: fontSize * 0.95,
              color: _ink,
              fontWeight: FontWeight.bold,
            ),
          ),
        ));
        // ٢) البسملة تحت اسم السورة (إلا الفاتحة آيتها الأولى هي البسملة، والتوبة بلا بسملة)
        if (sn != 1 && sn != 9) {
          text = _stripBasmala(text);
          children.add(Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              _basmala,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: textStyle,
            ),
          ));
        }
      }
      // ٣) الآيات
      spans.add(TextSpan(text: text));
      spans.add(TextSpan(text: ' ﴿${arNum(a.n)}﴾ ', style: markStyle));
    }
    flush();

    final credit = local ? localQuranCredit : 'نص المصحف من alquran.cloud';
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        ...children,
        if (credit.isNotEmpty) ...[
          const SizedBox(height: 16),
          Center(
            child: Text(credit,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: _ink.withOpacity(0.6))),
          ),
        ],
      ],
    ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLast = page >= widget.to;
    final isFirst = page <= widget.from;
    final total = widget.to - widget.from + 1;
    final index = page - widget.from + 1;

    final base = Theme.of(context);
    return Theme(
      data: base.copyWith(
        scaffoldBackgroundColor: _paper,
        appBarTheme: const AppBarTheme(
          backgroundColor: _paper,
          foregroundColor: _ink,
          surfaceTintColor: Colors.transparent,
        ),
        dividerColor: _accent.withOpacity(0.3),
      ),
      child: Scaffold(
        appBar: AppBar(
          title: Text('صفحة ${arNum(page)}'),
          actions: [
            IconButton(
              tooltip: 'تصغير الخط',
              onPressed: () => _size(-2),
              icon: const Icon(Icons.text_decrease),
            ),
            IconButton(
              tooltip: 'تكبير الخط',
              onPressed: () => _size(2),
              icon: const Icon(Icons.text_increase),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              LinearProgressIndicator(
                value: free ? page / 604 : index / total,
                minHeight: 3,
                color: _accent,
                backgroundColor: _band,
              ),
              Expanded(
                child: FutureBuilder<List<QuranAyah>>(
                  future: future,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Center(child: LoadingView(size: 64, message: 'نحمّل الصفحة'));
                    }
                    if (snap.hasError || snap.data == null || snap.data!.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('ما قدرنا نحمّل الصفحة. تأكد من الاتصال بالإنترنت.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: _ink)),
                              const SizedBox(height: 12),
                              FilledButton(
                                style: FilledButton.styleFrom(backgroundColor: _accent),
                                onPressed: () => _go(page),
                                child: const Text('إعادة المحاولة'),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    return TweenAnimationBuilder<double>(
                      key: ValueKey(page),
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                      builder: (_, v, child) => Opacity(
                        opacity: v,
                        child: Transform.translate(offset: Offset(0, 8 * (1 - v)), child: child),
                      ),
                      child: _body(snap.data!),
                    );
                  },
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            foregroundColor: _ink, side: const BorderSide(color: _accent)),
                        onPressed: isFirst ? null : () => _go(page - 1),
                        child: const Text('السابق'),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        free ? '${arNum(page)} / ٦٠٤' : '${arNum(index)} من ${arNum(total)}',
                        style: const TextStyle(color: _ink),
                      ),
                    ),
                    Expanded(
                      child: (isLast && !free)
                          ? FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: _accent),
                              onPressed: () async {
                                if (!widget.alreadyDone) await widget.onMarkDone!();
                                if (context.mounted) Navigator.of(context).pop();
                              },
                              child: Text(widget.alreadyDone ? 'إغلاق' : 'أنهيت وردي'),
                            )
                          : FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: _accent),
                              onPressed: isLast ? null : () => _go(page + 1),
                              child: const Text('التالي'),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

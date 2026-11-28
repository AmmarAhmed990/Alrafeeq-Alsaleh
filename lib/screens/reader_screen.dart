import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../data.dart';
import '../quran_source.dart';

class ReaderScreen extends StatefulWidget {
  final int from, to;
  final bool alreadyDone;
  final Future<void> Function() onMarkDone;
  final SharedPreferences prefs;
  const ReaderScreen({
    super.key,
    required this.from,
    required this.to,
    required this.alreadyDone,
    required this.onMarkDone,
    required this.prefs,
  });

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late final QuranRepo repo = QuranRepo(widget.prefs);
  late int page = widget.from;
  late double fontSize = widget.prefs.getDouble('qfont') ?? 26;
  late Future<List<QuranAyah>> future = repo.page(page);
  bool local = false;

  @override
  void initState() {
    super.initState();
    repo.hasLocal().then((v) {
      if (mounted) setState(() => local = v);
    });
  }

  void _go(int n) {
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
    final cs = Theme.of(context).colorScheme;
    final textStyle =
        GoogleFonts.amiriQuran(fontSize: fontSize, height: 2.1, color: cs.onSurface);
    final markStyle = TextStyle(fontSize: fontSize * 0.7, color: cs.primary);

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
      if (a.n == 1) {
        flush();
        children.add(Container(
          margin: const EdgeInsets.symmetric(vertical: 12),
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: cs.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            a.surah,
            style: GoogleFonts.amiriQuran(
              fontSize: fontSize * 0.9,
              color: cs.onPrimaryContainer,
              fontWeight: FontWeight.bold,
            ),
          ),
        ));
      }
      spans.add(TextSpan(text: a.text));
      spans.add(TextSpan(text: ' ﴿${arNum(a.n)}﴾ ', style: markStyle));
    }
    flush();

    final credit = local ? localQuranCredit : 'نص المصحف من alquran.cloud';
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        ...children,
        if (credit.isNotEmpty) ...[
          const SizedBox(height: 16),
          Center(
            child: Text(
              credit,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLast = page >= widget.to;
    final isFirst = page <= widget.from;
    final total = widget.to - widget.from + 1;
    final index = page - widget.from + 1;

    return Scaffold(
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
            LinearProgressIndicator(value: index / total, minHeight: 3),
            Expanded(
              child: FutureBuilder<List<QuranAyah>>(
                future: future,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError || snap.data == null || snap.data!.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('ما قدرنا نحمّل الصفحة. تأكد من الاتصال بالإنترنت.',
                                textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: () => _go(page),
                              child: const Text('إعادة المحاولة'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return _body(snap.data!);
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
                      onPressed: isFirst ? null : () => _go(page - 1),
                      child: const Text('السابق'),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text('${arNum(index)} من ${arNum(total)}'),
                  ),
                  Expanded(
                    child: isLast
                        ? FilledButton(
                            onPressed: () async {
                              if (!widget.alreadyDone) await widget.onMarkDone();
                              if (context.mounted) Navigator.of(context).pop();
                            },
                            child: Text(widget.alreadyDone ? 'إغلاق' : 'أنهيت وردي'),
                          )
                        : FilledButton(
                            onPressed: () => _go(page + 1),
                            child: const Text('التالي'),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

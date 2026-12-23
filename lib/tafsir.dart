import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'content.dart';
import 'data.dart';
import 'i18n.dart';
import 'responsive.dart';
import 'shimmer.dart';
import 'surahs.dart';

/// نافذة تفسير الآية (بالعربية دائماً)، وفوقه ترجمة المعنى في الواجهة الإنجليزية.
Future<void> showTafsir(BuildContext context, int surah, int ayah) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: cardColor(context),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => _TafsirSheet(surah: surah, ayah: ayah),
  );
}

class _TafsirSheet extends StatelessWidget {
  final int surah, ayah;
  const _TafsirSheet({required this.surah, required this.ayah});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final title = trf('{0} · الآية {1}', [
      trf('سورة {0}', [surahName(surah - 1, surahNames[surah - 1])]),
      arNum(ayah),
    ]);
    Widget heading(String t) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(tr(t), style: Theme.of(context).textTheme.titleMedium),
        );
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (_, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          Text(title, style: GoogleFonts.amiri(fontSize: 24, fontWeight: FontWeight.bold, color: cs.primary)),
          if (isEn) ...[
            heading('ترجمة المعنى'),
            AyahMeaningView(surah: surah, ayah: ayah, en: true),
            const Divider(height: 40),
          ],
          heading('تفسير الآية'),
          AyahMeaningView(surah: surah, ayah: ayah, en: false),
        ],
      ),
    );
  }
}

/// نص المعنى: Amiri للغتين، لأن Tajawal لا يحوي حروف النقل الإنجليزية مثل ā و ḥ.
TextStyle meaningText(bool en, Color color) =>
    GoogleFonts.amiri(fontSize: 18, height: en ? 1.6 : 1.9, color: color);

TextStyle englishText(Color color, {double size = 18}) =>
    GoogleFonts.amiri(fontSize: size, height: 1.6, color: color);

/// معنى آية واحدة مع حواشيها ومصدرها، كما هي بلا تعديل: التفسير الميسر، أو الترجمة الإنجليزية ([en]).
class AyahMeaningView extends StatefulWidget {
  final int surah, ayah;
  final bool en;
  const AyahMeaningView({super.key, required this.surah, required this.ayah, required this.en});

  @override
  State<AyahMeaningView> createState() => _AyahMeaningViewState();
}

class _AyahMeaningViewState extends State<AyahMeaningView> {
  late Future<AyahMeaning> future = _load();

  Future<AyahMeaning> _load() => ayahMeaning(widget.surah, widget.ayah, en: widget.en);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return FutureBuilder<AyahMeaning>(
      future: future,
      builder: (_, s) {
        if (s.connectionState != ConnectionState.done) return const SkeletonLines(lines: 3);
        final m = s.data;
        if (m == null) {
          return Column(children: [
            Text(tr('تعذّر التحميل. تأكد من الاتصال بالإنترنت.'), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: () => setState(() => future = _load()), child: Text(tr('إعادة المحاولة'))),
          ]);
        }
        return Directionality(
          textDirection: widget.en ? TextDirection.ltr : TextDirection.rtl,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SelectableText(m.text, style: meaningText(widget.en, cs.onSurface)),
            if (m.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              SelectableText(m.notes, style: englishText(cs.onSurfaceVariant, size: 15)),
            ],
            const SizedBox(height: 8),
            MeaningSource(m.version, en: widget.en),
          ]),
        );
      },
    );
  }
}

/// صاحب النص والمصدر ورقم الإصدار (شرط إعادة النشر).
class MeaningSource extends StatelessWidget {
  final String version;
  final bool en;
  final Color? color;
  const MeaningSource(this.version, {super.key, required this.en, this.color});

  @override
  Widget build(BuildContext context) => Text('${meaningAuthor(en)} · QuranEnc.com $version',
      style: TextStyle(fontSize: 13, height: 1.6, color: color ?? Theme.of(context).colorScheme.onSurfaceVariant));
}

import 'shimmer.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;

import 'data.dart';
import 'i18n.dart';
import 'responsive.dart';
import 'surahs.dart';

/// المصدر الوحيد المعتمد للتفسير: التفسير الميسر
/// (نخبة من العلماء · مجمع الملك فهد لطباعة المصحف الشريف)، عبر api.quran.com (المعرّف 16).
const tafsirId = 16;
const tafsirName = 'التفسير الميسر';
const tafsirAuthor = 'نخبة من العلماء · مجمع الملك فهد لطباعة المصحف الشريف';

final Map<String, String> _cache = {};

/// يجلب تفسير آية واحدة كنص عادي، ويحفظه في الذاكرة.
Future<String> fetchTafsir(int surah, int ayah) async {
  final key = '$surah:$ayah';
  final hit = _cache[key];
  if (hit != null) return hit;
  final res = await http
      .get(Uri.parse('https://api.quran.com/api/v4/tafsirs/$tafsirId/by_ayah/$surah:$ayah'))
      .timeout(const Duration(seconds: 20));
  if (res.statusCode != 200) throw Exception('tafsir ${res.statusCode}');
  final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  final text = _plain('${(j['tafsir'] as Map?)?['text'] ?? ''}');
  _cache[key] = text;
  return text;
}

/// يحوّل HTML البسيط في التفسير إلى نص بفقرات.
String _plain(String html) {
  var s = html
      .replaceAll(RegExp(r'<\s*br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</\s*(p|h\d|div|li)\s*>', caseSensitive: false), '\n\n')
      .replaceAll(RegExp(r'<[^>]+>'), '');
  const ent = {'&nbsp;': ' ', '&amp;': '&', '&quot;': '"', '&#39;': "'", '&lt;': '<', '&gt;': '>'};
  ent.forEach((k, v) => s = s.replaceAll(k, v));
  s = s.replaceAll(RegExp(r'[ \t]+\n'), '\n').replaceAll(RegExp(r'\n{3,}'), '\n\n');
  return s.trim();
}

/// نافذة تفسير الآية (بالعربية دائماً).
Future<void> showTafsir(BuildContext context, int surah, int ayah) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: cardColor(context),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _TafsirSheet(surah: surah, ayah: ayah),
  );
}

class _TafsirSheet extends StatefulWidget {
  final int surah, ayah;
  const _TafsirSheet({required this.surah, required this.ayah});

  @override
  State<_TafsirSheet> createState() => _TafsirSheetState();
}

class _TafsirSheetState extends State<_TafsirSheet> {
  late Future<String> future = fetchTafsir(widget.surah, widget.ayah);

  void _retry() => setState(() => future = fetchTafsir(widget.surah, widget.ayah));

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final title = trf('{0} · الآية {1}', [
      trf('سورة {0}', [surahName(widget.surah - 1, surahNames[widget.surah - 1])]),
      arNum(widget.ayah),
    ]);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (_, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          Text(tr('تفسير الآية'), style: GoogleFonts.amiri(fontSize: 24, fontWeight: FontWeight.bold, color: cs.primary)),
          Text(title, style: TextStyle(color: cs.onSurfaceVariant)),
          const SizedBox(height: 4),
          Text('$tafsirName · $tafsirAuthor',
              textDirection: TextDirection.rtl,
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
          const SizedBox(height: 16),
          FutureBuilder<String>(
            future: future,
            builder: (_, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: SkeletonLines(lines: 5),
                );
              }
              if (snap.hasError || (snap.data ?? '').isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(children: [
                    Text(tr('تعذّر تحميل التفسير. تأكد من الاتصال بالإنترنت.'), textAlign: TextAlign.center),
                    const SizedBox(height: 10),
                    OutlinedButton(onPressed: _retry, child: Text(tr('إعادة المحاولة'))),
                  ]),
                );
              }
              return SelectableText(
                snap.data!,
                textDirection: TextDirection.rtl,
                style: GoogleFonts.amiri(fontSize: 19, height: 2.0, color: cs.onSurface),
              );
            },
          ),
        ],
      ),
    );
  }
}

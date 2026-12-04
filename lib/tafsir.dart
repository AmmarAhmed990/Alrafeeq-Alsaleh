import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';
import 'i18n.dart';
import 'responsive.dart';
import 'surahs.dart';

/// مصدر تفسير من واجهة quran.com (api.quran.com/api/v4/tafsirs/<id>).
class TafsirSource {
  final int id;
  final String name; // الاسم الظاهر (يُترجم بـ tr)
  final String author;
  final bool english;
  const TafsirSource(this.id, this.name, this.author, {this.english = false});
}

/// مصادر التفسير المعتمدة في التطبيق. الأرقام من quran.com وتم التحقق منها.
const tafsirSources = <TafsirSource>[
  TafsirSource(16, 'التفسير الميسر', 'نخبة من العلماء · مجمع الملك فهد لطباعة المصحف الشريف'),
  TafsirSource(91, 'تفسير السعدي', 'الشيخ عبد الرحمن بن ناصر السعدي · تيسير الكريم الرحمن'),
  TafsirSource(14, 'تفسير ابن كثير', 'الحافظ ابن كثير · تفسير القرآن العظيم'),
  TafsirSource(169, 'Ibn Kathir (Abridged)', 'Hafiz Ibn Kathir · Darussalam', english: true),
];

final Map<String, String> _cache = {};

/// يجلب تفسير آية واحدة كنص عادي، ويحفظه في الذاكرة.
Future<String> fetchTafsir(int sourceId, int surah, int ayah) async {
  final key = '$sourceId:$surah:$ayah';
  final hit = _cache[key];
  if (hit != null) return hit;
  final res = await http
      .get(Uri.parse('https://api.quran.com/api/v4/tafsirs/$sourceId/by_ayah/$surah:$ayah'))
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

/// نافذة تفسير الآية: اختيار المصدر ثم عرض النص.
Future<void> showTafsir(BuildContext context, SharedPreferences prefs, int surah, int ayah) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: cardColor(context),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _TafsirSheet(prefs: prefs, surah: surah, ayah: ayah),
  );
}

class _TafsirSheet extends StatefulWidget {
  final SharedPreferences prefs;
  final int surah, ayah;
  const _TafsirSheet({required this.prefs, required this.surah, required this.ayah});

  @override
  State<_TafsirSheet> createState() => _TafsirSheetState();
}

class _TafsirSheetState extends State<_TafsirSheet> {
  late int src;
  late Future<String> future;

  @override
  void initState() {
    super.initState();
    final saved = widget.prefs.getInt('tafsir_src');
    final ok = tafsirSources.any((s) => s.id == saved && (isEn || !s.english));
    src = ok ? saved! : (isEn ? 169 : 16);
    future = fetchTafsir(src, widget.surah, widget.ayah);
  }

  void _pick(int id) {
    widget.prefs.setInt('tafsir_src', id);
    setState(() {
      src = id;
      future = fetchTafsir(src, widget.surah, widget.ayah);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final source = tafsirSources.firstWhere((s) => s.id == src);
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
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in tafsirSources.where((s) => isEn || !s.english))
              ChoiceChip(
                label: Text(tr(s.name)),
                selected: s.id == src,
                onSelected: (_) => _pick(s.id),
              ),
          ]),
          const SizedBox(height: 6),
          Text(tr(source.author), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
          const SizedBox(height: 16),
          FutureBuilder<String>(
            future: future,
            builder: (_, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snap.hasError) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(children: [
                    Text(tr('تعذّر تحميل التفسير. تأكد من الاتصال بالإنترنت.'), textAlign: TextAlign.center),
                    const SizedBox(height: 10),
                    OutlinedButton(onPressed: () => _pick(src), child: Text(tr('إعادة المحاولة'))),
                  ]),
                );
              }
              final text = snap.data!;
              if (text.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(tr('تفسير هذه الآية مذكور مع الآيات التي قبلها في هذا المصدر.'),
                      textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                );
              }
              return SelectableText(
                text,
                textDirection: source.english ? TextDirection.ltr : TextDirection.rtl,
                style: source.english
                    ? tt.bodyLarge?.copyWith(height: 1.7)
                    : GoogleFonts.amiri(fontSize: 19, height: 2.0, color: cs.onSurface),
              );
            },
          ),
        ],
      ),
    );
  }
}

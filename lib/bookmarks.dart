import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';
import 'i18n.dart';
import 'responsive.dart';
import 'surahs.dart';
import 'widgets.dart';

/// آية محفوظة مع ملاحظة اختيارية. تُحفظ في prefs تحت 'bookmarks' وتُزامن مع الحساب.
class Bookmark {
  final int sn, n, page;
  final String text;
  final String note;
  final int t; // وقت الحفظ (ms)
  const Bookmark(this.sn, this.n, this.page, this.text, this.note, this.t);

  Map<String, dynamic> toJson() => {'sn': sn, 'n': n, 'p': page, 'x': text, 'note': note, 't': t};
  static Bookmark fromJson(Map m) => Bookmark((m['sn'] as num).toInt(), (m['n'] as num).toInt(),
      (m['p'] as num).toInt(), '${m['x'] ?? ''}', '${m['note'] ?? ''}', (m['t'] as num?)?.toInt() ?? 0);

  Bookmark withNote(String v) => Bookmark(sn, n, page, text, v, t);
}

List<Bookmark> loadBookmarks(SharedPreferences p) {
  try {
    final raw = p.getString('bookmarks');
    if (raw == null) return [];
    return [for (final e in jsonDecode(raw) as List) Bookmark.fromJson(e as Map)];
  } catch (_) {
    return [];
  }
}

Future<void> saveBookmarks(SharedPreferences p, List<Bookmark> l) =>
    p.setString('bookmarks', jsonEncode([for (final b in l) b.toJson()]));

Bookmark? findBookmark(SharedPreferences p, int sn, int n) {
  for (final b in loadBookmarks(p)) {
    if (b.sn == sn && b.n == n) return b;
  }
  return null;
}

String ayahRef(int sn, int n) =>
    trf('{0} · الآية {1}', [trf('سورة {0}', [surahName(sn - 1, surahNames[sn - 1])]), arNum(n)]);

/// نافذة حفظ الآية أو تعديل ملاحظتها أو إزالتها. ترجع true إذا تغيّر شيء.
Future<bool> editBookmark(BuildContext context, SharedPreferences p,
    {required int sn, required int n, required int page, required String text}) async {
  final existing = findBookmark(p, sn, n);
  final c = TextEditingController(text: existing?.note ?? '');
  final result = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: cardColor(context),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(existing == null ? tr('حفظ الآية') : tr('الآية محفوظة'), style: Theme.of(ctx).textTheme.titleMedium),
        Text(ayahRef(sn, n), style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 14),
        TextField(
          controller: c,
          maxLength: 300,
          minLines: 2,
          maxLines: 5,
          decoration: InputDecoration(hintText: tr('اكتب ملاحظتك (اختياري)')),
        ),
        const SizedBox(height: 8),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          onPressed: () => Navigator.pop(ctx, 'save'),
          child: Text(existing == null ? tr('حفظ') : tr('حفظ الملاحظة')),
        ),
        if (existing != null) ...[
          const SizedBox(height: 8),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, 'remove'),
            child: Text(tr('إزالة من المحفوظات')),
          ),
        ],
      ]),
    ),
  );
  final note = c.text.trim();
  c.dispose();
  if (result == null) return false;
  final l = loadBookmarks(p)..removeWhere((b) => b.sn == sn && b.n == n);
  if (result == 'save') {
    l.insert(0, existing?.withNote(note) ?? Bookmark(sn, n, page, text, note, DateTime.now().millisecondsSinceEpoch));
  }
  await saveBookmarks(p, l);
  return true;
}

/// صفحة «آياتي المحفوظة».
class BookmarksScreen extends StatefulWidget {
  final SharedPreferences prefs;
  final void Function(int page) onOpen;
  const BookmarksScreen({super.key, required this.prefs, required this.onOpen});

  @override
  State<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends State<BookmarksScreen> {
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final list = loadBookmarks(widget.prefs);
    return Scaffold(
      appBar: AppBar(title: Text(tr('آياتي المحفوظة'))),
      body: list.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(tr('لا توجد آيات محفوظة بعد. اضغط على أي آية في المصحف واختر «حفظ الآية».'),
                    textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
              ),
            )
          : PageColumn(children: [
              for (final b in list)
                LiftTile(
                  onTap: () => widget.onOpen(b.page),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Icon(Icons.bookmark, color: cs.secondary, size: 20),
                      const SizedBox(width: 6),
                      Expanded(child: Text(ayahRef(b.sn, b.n), style: const TextStyle(fontWeight: FontWeight.w700))),
                      IconButton(
                        tooltip: tr('تعديل'),
                        icon: const Icon(Icons.edit_note),
                        onPressed: () async {
                          if (await editBookmark(context, widget.prefs,
                                  sn: b.sn, n: b.n, page: b.page, text: b.text) &&
                              mounted) {
                            setState(() {});
                          }
                        },
                      ),
                    ]),
                    if (b.text.isNotEmpty)
                      Text('﴿${b.text}﴾',
                          textDirection: TextDirection.rtl,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.amiriQuran(fontSize: 18, height: 1.9, color: cs.onSurface)),
                    if (b.note.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: cs.secondaryContainer.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(b.note),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(trf('صفحة {0}', [arNum(b.page)]),
                        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                  ]),
                ),
            ]),
    );
  }
}

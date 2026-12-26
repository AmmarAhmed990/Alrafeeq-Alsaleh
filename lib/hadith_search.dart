import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;

import 'content.dart';

/// بحث في نص الأحاديث كاملاً على الجهاز: يتحمّل الخطأ الإملائي والكلمات الناقصة، ويرتّب الأقرب أولاً.
/// يعيد أرقام الأحاديث فقط، والنص المعروض دائماً من ملفات المصدر.
class HadithSearch {
  final _words = <String, List<(int, int)>>{}; // الكلمة -> (ترتيب الحديث، موضعها)
  final List<int> _ids = [];

  HadithSearch(Map<int, String> texts) {
    for (final e in texts.entries) {
      final doc = _ids.length;
      _ids.add(e.key);
      for (final (i, w) in _tokens(e.value).indexed) {
        (_words[w] ??= []).add((doc, i));
      }
    }
  }

  /// كلمات السؤال نفسه، لا كلمات الحديث.
  static final _skip = {
    for (final w in const [
      'حديث', 'الحديث', 'احاديث', 'الأحاديث', 'عن', 'في', 'من', 'على', 'إلى', 'أن', 'إن', 'ما', 'هو', 'هي', 'اللي', 'الذي', 'التي', //
      'أبغى', 'ابغا', 'أبي', 'أريد', 'اريد', 'جيب', 'هات', 'أعطني', 'عطني', 'لي', 'ابحث', 'دور', 'يقول', 'يتكلم', 'فيه', 'قال', 'رسول', 'الله', //
      'النبي', 'صلى', 'عليه', 'وسلم', 'hadith', 'about', 'the', 'a', 'an', 'of', 'on', 'in', 'is', 'to', 'find', 'me',
    ])
      _stem(plainText(w)),
  };

  /// يحذف حروف العطف والجر و«ال» من أول الكلمة، فتتطابق «والصبر» و«الصبر» و«صبر».
  static String _stem(String w) {
    for (final p in const ['وال', 'بال', 'فال', 'كال', 'لل', 'ال', 'و', 'ف', 'ب', 'ل']) {
      if (w.length - p.length >= 3 && w.startsWith(p)) return w.substring(p.length);
    }
    return w;
  }

  static List<String> _tokens(String s) => [
        for (final w in plainText(s).replaceAll(RegExp(r"[^a-z0-9\u0621-\u064A']+"), ' ').split(' '))
          if (w.isNotEmpty) _stem(w),
      ];

  static bool _oneEdit(String a, String b) {
    if ((a.length - b.length).abs() > 1) return false;
    if (a.length > b.length) (a, b) = (b, a);
    var i = 0;
    while (i < a.length && a[i] == b[i]) {
      i++;
    }
    return a.length == b.length ? a.substring(i + 1) == b.substring(i + 1) : a.substring(i) == b.substring(i + 1);
  }

  /// قرب الكلمتين: ١ تطابق، وأقل لزيادة في آخر الكلمة أو حرف مختلف، و٠ لا علاقة.
  static double _near(String q, String w, bool typing) {
    if (q == w) return 1;
    if (q.length >= 3 && w.startsWith(q) && (typing || w.length - q.length <= 3)) return 0.85;
    if (w.length >= 3 && q.startsWith(w) && q.length - w.length <= 2) return 0.75;
    if (q.length >= 4 && w.length >= 4 && _oneEdit(q, w)) return 0.65;
    return 0;
  }

  /// [typing]: آخر كلمة قد تكون ناقصة. النتيجة: رقم الحديث ودرجته (١ = كل الكلمات)، وتزيد للكلمات المتتالية.
  Map<int, double> score(String query, {bool typing = false, double min = 0.55}) {
    var q = _tokens(query);
    final useful = q.where((w) => !_skip.contains(w)).toList();
    if (useful.isNotEmpty) q = useful;
    if (q.isEmpty) return const {};
    final n = _ids.length;
    var total = 0.0;
    final sum = <int, double>{};
    final at = <int, Map<int, List<int>>>{}; // الحديث -> ترتيب كلمة السؤال -> مواضعها
    for (final (qi, w) in q.indexed) {
      final best = <int, double>{};
      _words.forEach((v, posts) {
        final s = _near(w, v, typing && qi == q.length - 1);
        if (s == 0) return;
        for (final (d, i) in posts) {
          if (s > (best[d] ?? 0)) best[d] = s;
          ((at[d] ??= {})[qi] ??= []).add(i);
        }
      });
      final weight = log((n + 1) / (best.length + 1)) + 0.3; // الكلمة النادرة أهم
      total += weight;
      best.forEach((d, s) => sum[d] = (sum[d] ?? 0) + s * weight);
    }
    final out = <int, double>{};
    sum.forEach((d, s) {
      var r = s / total;
      if (r < min) return;
      final m = at[d]!;
      var pairs = 0;
      for (var i = 0; i + 1 < q.length; i++) {
        final a = m[i], b = m[i + 1];
        if (a != null && b != null && a.any((x) => b.any((y) => y > x && y - x <= 3))) pairs++;
      }
      if (q.length > 1) r += 0.4 * pairs / (q.length - 1);
      out[_ids[d]] = r;
    });
    return out;
  }

  static List<int> _sorted(Map<int, double> m) =>
      (m.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => e.key).toList();

  List<int> search(String query, {bool typing = false}) => _sorted(score(query, typing: typing));

  /// يجمع نتائج ما كتبه المستخدم مع العبارات التي اقترحها رفيق، والأقرب أولاً.
  List<int> searchAll(String query, List<String> phrases, {int limit = 12}) {
    final all = {...score(query, min: 0.8)};
    for (final x in phrases) {
      score(x, min: 0.7).forEach((id, s) => all[id] = max(all[id] ?? 0, s));
    }
    return _sorted(all).take(limit).toList();
  }
}

Future<HadithSearch>? _search;

/// يُحمَّل عند فتح صفحة الأحاديث (نحو ١٥٠ كيلوبايت مضغوطاً).
Future<HadithSearch> hadithSearch() => _search ??= () async {
      final ix = await hadithIndex();
      final j = jsonDecode(await rootBundle.loadString('assets/hadith/search.json')) as Map<String, dynamic>;
      return HadithSearch({for (final e in j.entries) int.parse(e.key): '${e.value} ${ix.title(int.parse(e.key), true)}'});
    }()
        .catchError((Object e) {
      _search = null;
      throw e;
    });

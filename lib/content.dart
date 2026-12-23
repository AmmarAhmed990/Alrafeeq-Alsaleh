import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// محتوى جاهز داخل التطبيق، بلا أي تعديل على نصه (شرط المصدر). يُحدَّث بـ tools/build_content.py:
/// الأحاديث المشروحة من HadeethEnc.com، والتفسير الميسر وترجمة معاني القرآن من QuranEnc.com.

Future<dynamic> _load(String path) async => jsonDecode(await rootBundle.loadString(path));

/// يحفظ التحميل الناجح فقط، فتنفع إعادة المحاولة بعد الخطأ.
Future<T> _once<T>(Map<Object, Future<T>> cache, Object key, Future<T> Function() load) =>
    cache[key] ??= load().catchError((Object e) {
      cache.remove(key);
      throw e;
    });

// ---------- الأحاديث ----------

class Hadith {
  final Map<String, dynamic> _j;
  const Hadith(this._j);

  int get id => _j['id'] as int;
  String _s(bool en, int i) => '${(_j[en ? 'en' : 'ar'] as List)[i]}';
  String text(bool en) => _s(en, 0);
  String explanation(bool en) => _s(en, 1);
  String takhrij(bool en) => _s(en, 2);
  String grade(bool en) => _s(en, 3);
  String get references => '${(_j['ar'] as List)[4]}';
  List<String> benefits(bool en) => [for (final x in _j[en ? 'fe' : 'fa'] as List) '$x'];
  List<(String, String)> get words => [for (final x in _j['w'] as List) ('${x[0]}', '${x[1]}')];
  String link(bool en) => 'https://hadeethenc.com/${en ? 'en' : 'ar'}/browse/hadith/$id';
}

class HadithTopic {
  final String ar, en;
  final List<int> ids;
  const HadithTopic(this.ar, this.en, this.ids);
  String title(bool e) => e ? en : ar;
}

class HadithIndex {
  final Map<String, dynamic> _j;
  late final List<HadithTopic> topics = [
    for (final t in _j['topics'] as List) HadithTopic('${t['ar']}', '${t['en']}', (t['h'] as List).cast<int>()),
  ];
  late final Map<String, dynamic> _items = _j['items'] as Map<String, dynamic>;
  HadithIndex(this._j);

  int get count => _items.length;
  String version(bool en) => '${(_j['v'] as Map)[en ? 'en' : 'ar']}';
  int chunk(int id) => (_items['$id'] as List)[0] as int;
  String title(int id, bool en) => '${(_items['$id'] as List)[en ? 2 : 1]}';

  late final Map<int, String> _plain = {
    for (final e in _items.entries) int.parse(e.key): plainText('${(e.value as List)[1]} ${(e.value as List)[2]}'),
  };

  List<int> search(String q) {
    final words = plainText(q).split(' ').where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return const [];
    return [
      for (final e in _plain.entries)
        if (words.every(e.value.contains)) e.key,
    ];
  }
}

/// نص للبحث فقط: بلا تشكيل، والألفات والياءات موحّدة.
String plainText(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[\u0610-\u061A\u064B-\u065F\u0670\u0640]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

final _index = <Object, Future<HadithIndex>>{};
final _chunks = <Object, Future<List<Hadith>>>{};
final _daily = <Object, Future<List<dynamic>>>{};

Future<HadithIndex> hadithIndex() =>
    _once(_index, 0, () async => HadithIndex(await _load('assets/hadith/index.json') as Map<String, dynamic>));

Future<Hadith> _hadith(int id, int chunk) async {
  final list = await _once(_chunks, chunk, () async => [
        for (final h in await _load('assets/hadith/c$chunk.json') as List) Hadith(h as Map<String, dynamic>),
      ]);
  return list.firstWhere((h) => h.id == id);
}

Future<Hadith> hadithById(int id) async => _hadith(id, (await hadithIndex()).chunk(id));

/// «حديث اليوم»: قصير من الصحيحين، يتغير كل يوم.
Future<Hadith> hadithOfDay(DateTime now) async {
  final l = await _once(_daily, 0, () async => await _load('assets/hadith/daily.json') as List);
  final day = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(2024)).inDays;
  final x = l[(day * 7 + 3) % l.length] as List;
  return _hadith(x[0] as int, x[1] as int);
}

// ---------- معاني القرآن: التفسير الميسر بالعربية، وترجمة المعاني بالإنجليزية ----------

/// المصدر الوحيد المعتمد للتفسير: التفسير الميسر.
String meaningAuthor(bool en) => en
    ? 'Saheeh International · Noor International Center'
    : 'التفسير الميسر · نخبة من العلماء · مجمع الملك فهد لطباعة المصحف الشريف';

class AyahMeaning {
  final String text, notes, version;
  const AyahMeaning(this.text, this.notes, this.version);
}

final _suras = <Object, Future<Map<String, dynamic>>>{};

Future<AyahMeaning> ayahMeaning(int surah, int ayah, {required bool en}) async {
  final path = 'assets/quran_${en ? 'en' : 'ar'}/$surah.json';
  final j = await _once(_suras, path, () async => await _load(path) as Map<String, dynamic>);
  final a = (j['a'] as List)[ayah - 1] as List;
  return AyahMeaning('${a[0]}', '${a[1]}', '${j['v']}');
}

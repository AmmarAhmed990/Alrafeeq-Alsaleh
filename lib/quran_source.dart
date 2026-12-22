import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class QuranAyah {
  final String text;
  final int n; // رقم الآية في السورة
  final String surah; // اسم السورة
  final int sn; // رقم السورة (٠ إذا غير معروف)
  const QuranAyah(this.text, this.n, this.surah, [this.sn = 0]);
}

/// مصدر نص المصحف.
///
/// 1) إذا وُجد الملف assets/quran/pages.json وفيه بيانات، يُقرأ منه (بدون إنترنت).
///    الشكل المطلوب:
///    { "1": [ {"surah": "سورة الفاتحة", "n": 1, "text": "..."} , ... ], "2": [...], ... "604": [...] }
///    المفتاح هو رقم صفحة المصحف من ١ إلى ٦٠٤.
/// 2) وإلا يُجلب نص الصفحة من alquran.cloud ويُحفظ على الجهاز بعد أول قراءة.
class QuranRepo {
  final SharedPreferences prefs;
  QuranRepo(this.prefs);

  Map<String, dynamic>? _local;
  Future<void>? _localLoad;

  // كل الطلبات تنتظر نفس التحميل، فلا يذهب طلب إلى الإنترنت قبل اكتماله.
  Future<void> _initLocal() => _localLoad ??= _loadLocal();

  Future<void> _loadLocal() async {
    try {
      final s = await rootBundle.loadString('assets/quran/pages.json');
      final j = jsonDecode(s);
      if (j is Map && j.isNotEmpty) _local = Map<String, dynamic>.from(j);
    } catch (_) {
      _local = null;
    }
  }

  Future<bool> hasLocal() async {
    await _initLocal();
    return _local != null;
  }

  Future<List<QuranAyah>> page(int n) async {
    await _initLocal();
    if (_local != null) {
      final l = _local!['$n'];
      if (l is List && l.isNotEmpty) {
        return [
          for (final a in l)
            QuranAyah('${a['text']}', (a['n'] as num).toInt(), '${a['surah']}',
            a['sn'] is num ? (a['sn'] as num).toInt() : 0)
        ];
      }
    }
    return _online(n);
  }

  List<QuranAyah> _decode(String body) {
    final list = jsonDecode(body) as List;
    return [
      for (final a in list)
        QuranAyah('${a['text']}', (a['n'] as num).toInt(), '${a['surah']}',
            a['sn'] is num ? (a['sn'] as num).toInt() : 0)
    ];
  }

  Future<List<QuranAyah>> _online(int n) async {
    final key = 'quran:v2:$n';
    final cached = prefs.getString(key);
    if (cached != null) return _decode(cached);

    final res = await http
        .get(Uri.parse('https://api.alquran.cloud/v1/page/$n/quran-uthmani'))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw 'http ${res.statusCode}';
    final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final ayahs = j['data']['ayahs'] as List;
    final simple = [
      for (final a in ayahs)
        {'text': a['text'], 'n': a['numberInSurah'], 'surah': a['surah']['name'], 'sn': a['surah']['number']}
    ];
    await prefs.setString(key, jsonEncode(simple));
    return _decode(jsonEncode(simple));
  }
}

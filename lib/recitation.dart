import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class Reciter {
  final String id, name;
  const Reciter(this.id, this.name);
}

/// القارئ: علي جابر من quran.com (ملف السورة كاملاً مع توقيت كل آية).
const reciters = [
  Reciter('jaber', 'علي جابر'),
];

String reciterName(String id) =>
    reciters.firstWhere((r) => r.id == id, orElse: () => reciters.first).name;

@immutable
class AyahRef {
  final int sn, n;
  const AyahRef(this.sn, this.n);
  @override
  bool operator ==(Object o) => o is AyahRef && o.sn == sn && o.n == n;
  @override
  int get hashCode => sn * 1000 + n;
}

class _Timings {
  final String url;
  final Map<int, List<int>> t; // رقم الآية -> [من، إلى] بالملي ثانية
  const _Timings(this.url, this.t);
}

/// تشغيل تلاوة الآيات: يبدأ من الآية المضغوطة ويكمل آيات الصفحة.
class Recitation {
  final SharedPreferences prefs;
  final AudioPlayer player = AudioPlayer();
  final ValueNotifier<AyahRef?> current = ValueNotifier(null);
  final ValueNotifier<bool> playing = ValueNotifier(false);

  /// آيات الصفحة الحالية بالترتيب.
  List<AyahRef> queue = [];

  String? _src;
  _Timings? _tim;
  int _timSn = 0;
  final _subs = <StreamSubscription>[];

  Recitation(this.prefs) {
    _subs.add(player.onPositionChanged.listen(_onPos));
    _subs.add(player.onPlayerComplete.listen((_) => _onDone()));
    _subs.add(player.onPlayerStateChanged
        .listen((s) => playing.value = s == PlayerState.playing));
  }

  String get reciter => 'jaber';

  bool _seeking = false;

  AyahRef? _next(AyahRef a) {
    final i = queue.indexOf(a);
    if (i < 0 || i + 1 >= queue.length) return null;
    return queue[i + 1];
  }

  Future<_Timings?> _timings(int sn) async {
    if (_tim != null && _timSn == sn) return _tim;
    final key = 'qdc158:v1:$sn';
    String? raw = prefs.getString(key);
    if (raw == null) {
      final res = await http
          .get(Uri.parse(
              'https://api.qurancdn.com/api/qdc/audio/reciters/158/audio_files?chapter=$sn&segments=true'))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return null;
      final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final files = j['audio_files'] as List?;
      if (files == null || files.isEmpty) return null;
      final f = files.first as Map<String, dynamic>;
      final t = <String, List<int>>{};
      for (final v in (f['verse_timings'] as List? ?? const [])) {
        final k = '${v['verse_key']}'.split(':');
        if (k.length != 2) continue;
        t[k[1]] = [(v['timestamp_from'] as num).toInt(), (v['timestamp_to'] as num).toInt()];
      }
      if (t.isEmpty || f['audio_url'] == null) return null;
      raw = jsonEncode({'url': f['audio_url'], 't': t});
      await prefs.setString(key, raw);
    }
    final m = jsonDecode(raw) as Map<String, dynamic>;
    final t = <int, List<int>>{
      for (final e in (m['t'] as Map).entries)
        int.parse('${e.key}'): [for (final x in e.value as List) (x as num).toInt()]
    };
    _tim = _Timings('${m['url']}', t);
    _timSn = sn;
    return _tim;
  }

  /// يقفز إلى موضع داخل الملف ويتأكد أن القفزة تمت فعلاً
  /// (بعض الأجهزة تتجاهل القفز إذا جاء قبل جاهزية الملف).
  Future<void> _seekSure(Duration d) async {
    for (var i = 0; i < 12; i++) {
      await player.seek(d);
      await Future.delayed(const Duration(milliseconds: 150));
      final pos = await player.getCurrentPosition();
      if (pos != null && (pos - d).inMilliseconds.abs() < 1500) return;
    }
  }

  /// يبدأ التلاوة من الآية المضغوطة نفسها. يرجع false إذا تعذّر التشغيل.
  Future<bool> playFrom(AyahRef a) async {
    try {
      final t = await _timings(a.sn);
      final r = t?.t[a.n];
      if (t == null || r == null) {
        current.value = null;
        return false;
      }
      _seeking = true;
      current.value = a;
      await player.setVolume(0); // لا نُسمع بداية السورة أثناء القفز
      if (_src != t.url) {
        await player.stop();
        await player.setSource(UrlSource(t.url));
        _src = t.url;
      }
      await player.resume();
      await _seekSure(Duration(milliseconds: r[0]));
      await player.setVolume(1);
      _seeking = false;
      return true;
    } catch (_) {
      _seeking = false;
      try {
        await player.setVolume(1);
      } catch (_) {}
      current.value = null;
      return false;
    }
  }

  void _onPos(Duration p) {
    final cur = current.value;
    if (_seeking || cur == null || _tim == null || _timSn != cur.sn) return;
    final ms = p.inMilliseconds;
    final r = _tim!.t[cur.n];
    if (r == null || ms < r[1] - 40) return;
    final nx = _next(cur);
    if (nx != null && nx.sn == cur.sn && _tim!.t.containsKey(nx.n)) {
      current.value = nx; // الملف متصل، نكمل الآية التالية بدون توقف
    } else {
      player.pause(); // آخر آية في الصفحة
      current.value = null;
    }
  }

  void _onDone() {
    _src = null; // المشغّل يحرر الملف عند الانتهاء
    current.value = null;
  }

  Future<void> toggle() async {
    if (playing.value) {
      await player.pause();
    } else if (current.value != null) {
      await player.resume();
    }
  }

  Future<void> stop() async {
    current.value = null;
    _src = null; // stop يحرر الملف، فنعيد تحميله في المرة القادمة
    try {
      await player.stop();
    } catch (_) {}
  }

  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    player.dispose();
    current.dispose();
    playing.dispose();
  }
}

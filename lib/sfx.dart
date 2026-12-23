import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

import 'sfx_url_stub.dart' if (dart.library.js_interop) 'sfx_url_web.dart';

AudioPlayer? _player;

/// رنّات قصيرة من assets/sounds: correct.mp3 (إجابة صحيحة) وdone.mp3 (إتمام مهمة).
/// في الويب نمرّر رابط الملف بأنفسنا، لأن AssetSource يتجاهل assetBase (v/<الإصدار>/) فيرجع 404.
/// في أندرويد لا توقف تلاوة تعمل في الخلفية، ولا تُسمع والجوال صامت.
Future<void> playSfx(String file, {double volume = 0.6}) async {
  try {
    var p = _player;
    if (p == null) {
      p = _player = AudioPlayer();
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await p.setAudioContext(
            AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers, respectSilence: true).build());
      }
    }
    await p.stop();
    await p.play(kIsWeb ? UrlSource(sfxUrl('assets/sounds/$file')) : AssetSource('sounds/$file'), volume: volume);
  } catch (_) {}
}

import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// أصوات هادئة اختيارية (مطفأة افتراضياً): عند إتمام الورد، وعند اكتمال حلقة التسبيح.
class CalmSounds {
  static const key = 'calm_sounds';
  static final _player = AudioPlayer();

  static Future<void> _play(String file) async {
    try {
      final p = await SharedPreferences.getInstance();
      if (!(p.getBool(key) ?? false)) return;
      await _player.stop();
      await _player.play(AssetSource('sounds/$file'), volume: 0.6);
    } catch (_) {}
  }

  static Future<void> done() => _play('done.wav');
  static Future<void> tasbeeh() => _play('tasbeeh.wav');
}

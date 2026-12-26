import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'i18n.dart';
import 'speech_bridge_stub.dart' if (dart.library.js_interop) 'speech_bridge_web.dart';

enum MicState { idle, listening, writing }

/// زر الكلام بدل الكتابة (الويب فقط): يُسجَّل الصوت ويكتبه Gemini نصاً في دالة rafeeq، ثم يصل عبر [onText].
/// يحتاج الدخول. ينتهي التسجيل بالضغط مرة ثانية أو بعد ٤٥ ثانية.
class MicButton extends StatefulWidget {
  final bool enabled;
  final ValueChanged<String> onText;
  final ValueChanged<MicState> onState;
  const MicButton({super.key, required this.onText, required this.onState, this.enabled = true});

  static final bool supported = recSupported();

  @override
  State<MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<MicButton> {
  MicState state = MicState.idle;

  void _set(MicState s) {
    if (!mounted) return;
    setState(() => state = s);
    widget.onState(s);
  }

  void _msg(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _toggle() async {
    if (state == MicState.writing) return;
    if (state == MicState.listening) {
      recStop(); // النتيجة تصل عبر recWait في _onAudio
      return;
    }
    final err = await recStart();
    if (!mounted) return;
    if (err.isNotEmpty) {
      _msg(err == 'denied'
          ? tr('اسمح للموقع باستخدام الميكروفون من إعدادات المتصفح.')
          : tr('ما قدرت أسمعك. جرّب مرة ثانية، أو استخدم ميكروفون لوحة المفاتيح.'));
      return;
    }
    _set(MicState.listening);
    _onAudio(await recWait());
  }

  Future<void> _onAudio(String b64) async {
    if (!mounted) return;
    _set(b64.isEmpty ? MicState.idle : MicState.writing);
    if (b64.isEmpty) return _msg(tr('ما قدرت أسمعك. جرّب مرة ثانية، أو استخدم ميكروفون لوحة المفاتيح.'));
    var t = '';
    try {
      final res = await Supabase.instance.client.functions.invoke('rafeeq', body: {
        'audio': {'data': b64, 'mime': 'audio/wav'},
        'lang': appLang.value == 'en' ? 'en' : 'ar',
      });
      t = ((res.data as Map?)?['text'] ?? '').toString().trim();
      if (t.isEmpty) _msg(tr('ما قدرت أسمعك. جرّب مرة ثانية، أو استخدم ميكروفون لوحة المفاتيح.'));
    } catch (_) {
      _msg(tr('ما قدرت أحوّل الصوت الآن. جرّب بعد قليل.'));
    }
    _set(MicState.idle);
    if (t.isNotEmpty && mounted) widget.onText(t);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final on = state == MicState.listening;
    return IconButton(
      tooltip: on ? tr('إيقاف') : tr('تكلّم'),
      onPressed: !widget.enabled || state == MicState.writing ? null : _toggle,
      style: on ? IconButton.styleFrom(backgroundColor: cs.errorContainer) : null,
      icon: state == MicState.writing
          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : Icon(on ? Icons.stop : Icons.mic_none, color: on ? cs.onErrorContainer : cs.primary),
    );
  }
}

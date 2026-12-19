// الجسر إلى window.rafeeqSpeech في web_static/push.js (Web Speech API).
import 'dart:js_interop';

@JS('rafeeqSpeech')
external _Speech? get _sp;

extension type _Speech._(JSObject _) implements JSObject {
  external bool supported();
  external void start(JSString lang, JSFunction onText, JSFunction onEnd);
  external void stop();
}

bool speechSupported() {
  try {
    return _sp?.supported() ?? false;
  } catch (_) {
    return false;
  }
}

void speechStart(String lang, void Function(String) onText, void Function(String) onEnd) {
  final s = _sp;
  if (s == null) return onEnd('unsupported');
  s.start(lang.toJS, ((JSString t) => onText(t.toDart)).toJS, ((JSString e) => onEnd(e.toDart)).toJS);
}

void speechStop() => _sp?.stop();

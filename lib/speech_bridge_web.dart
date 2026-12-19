// الجسر إلى window.rafeeqRec في web_static/push.js (تسجيل الصوت WAV ثم تحويله نصاً في دالة rafeeq).
import 'dart:js_interop';

@JS('rafeeqRec')
external _Rec? get _r;

extension type _Rec._(JSObject _) implements JSObject {
  external bool supported();
  external JSPromise<JSString> start();
  external JSPromise<JSString> stop();
  external JSPromise<JSString> wait();
}

bool recSupported() {
  try {
    return _r?.supported() ?? false;
  } catch (_) {
    return false;
  }
}

Future<String> _call(JSPromise<JSString>? p, String fallback) async {
  if (p == null) return fallback;
  try {
    return (await p.toDart).toDart;
  } catch (_) {
    return fallback;
  }
}

/// '' عند البدء، أو denied / error
Future<String> recStart() => _call(_r?.start(), 'error');

/// الصوت WAV بصيغة base64، أو '' إذا فشل
Future<String> recStop() => _call(_r?.stop(), '');
Future<String> recWait() => _call(_r?.wait(), '');

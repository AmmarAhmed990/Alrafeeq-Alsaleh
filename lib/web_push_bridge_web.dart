// الجسر إلى web_static/push.js (window.rafeeqPush).
import 'dart:js_interop';

@JS('rafeeqPush')
external _RafeeqPush? get _rp;

extension type _RafeeqPush._(JSObject _) implements JSObject {
  external JSPromise<JSString> state();
  external JSPromise<JSString> enable(JSString key);
  external JSPromise<JSString> current();
  external JSPromise<JSString> disable();
}

/// push.js يُحمَّل بـ defer، فقد يتأخر قليلاً عن أول تشغيل.
Future<_RafeeqPush?> _ready() async {
  for (var i = 0; i < 20 && _rp == null; i++) {
    await Future.delayed(const Duration(milliseconds: 100));
  }
  return _rp;
}

Future<String> bridgeState() async {
  final r = await _ready();
  if (r == null) return 'unsupported';
  try {
    return (await r.state().toDart).toDart;
  } catch (_) {
    return 'unsupported';
  }
}

/// تُستدعى مباشرة من ضغطة المستخدم وبلا انتظار قبلها: سفاري يطلب ذلك لإظهار نافذة الإذن.
Future<String> bridgeEnable(String key) async {
  final r = _rp;
  if (r == null) return '';
  try {
    return (await r.enable(key.toJS).toDart).toDart;
  } catch (_) {
    return '';
  }
}

Future<String> bridgeCurrent() async {
  final r = await _ready();
  if (r == null) return '';
  try {
    return (await r.current().toDart).toDart;
  } catch (_) {
    return '';
  }
}

Future<String> bridgeDisable() async {
  final r = await _ready();
  if (r == null) return '';
  try {
    return (await r.disable().toDart).toDart;
  } catch (_) {
    return '';
  }
}

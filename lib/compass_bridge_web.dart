// الجسر إلى window.rafeeqCompass في web_static/push.js (اتجاه الجوال من مستشعر المتصفح).
import 'dart:js_interop';

@JS('rafeeqCompass')
external _Compass? get _c;

extension type _Compass._(JSObject _) implements JSObject {
  external bool needsPermission();
  external JSPromise<JSString> request();
  external void start(JSFunction onHeading);
  external void stop();
}

bool compassNeedsPermission() {
  try {
    return _c?.needsPermission() ?? false;
  } catch (_) {
    return false;
  }
}

/// يُستدعى من الضغطة مباشرة (شرط سفاري).
Future<bool> compassRequest() async {
  final c = _c;
  if (c == null) return false;
  try {
    return (await c.request().toDart).toDart == 'granted';
  } catch (_) {
    return false;
  }
}

void compassStart(void Function(double) onHeading) =>
    _c?.start(((JSNumber h) => onHeading(h.toDartDouble)).toJS);

void compassStop() => _c?.stop();

import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

@JS('rafeeqDownload')
external JSBoolean? _download(JSString b64, JSString name);

bool get canDownload => true;

/// تنزيل الصورة على الجهاز (window.rafeeqDownload في push.js).
bool downloadPng(Uint8List bytes, String name) {
  try {
    return _download(base64Encode(bytes).toJS, name.toJS)?.toDart ?? false;
  } catch (_) {
    return false;
  }
}

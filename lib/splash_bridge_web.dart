// يخبر شاشة البداية في الصفحة (tools/splash.html) أن التطبيق جاهز، فتفتحه بعد أن تكتمل حركتها.
import 'dart:js_interop';

@JS('rafeeqAppReady')
external JSFunction? get _ready;

void splashAppReady() => _ready?.callAsFunction();

@JS('history.state')
external JSAny? get _state;
@JS('history.replaceState')
external void _replaceState(JSAny? state, String title, String url);

/// يحذف رمز الدعوة (?g=) من شريط العنوان بلا إعادة تحميل.
void forgetInviteUrl() {
  final u = Uri.base;
  _replaceState(_state, '', u.hasFragment ? '${u.path}#${u.fragment}' : u.path);
}

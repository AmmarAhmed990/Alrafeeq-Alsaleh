// يخبر شاشة البداية في الصفحة (tools/splash.html) أن التطبيق جاهز، فتفتحه بعد أن تكتمل حركتها.
import 'dart:js_interop';

@JS('rafeeqAppReady')
external JSFunction? get _ready;

void splashAppReady() => _ready?.callAsFunction();

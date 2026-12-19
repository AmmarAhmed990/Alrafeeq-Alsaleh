// خارج الويب: لا زر ميكروفون (ميكروفون لوحة المفاتيح يكفي في التطبيق).
bool speechSupported() => false;
void speechStart(String lang, void Function(String) onText, void Function(String) onEnd) => onEnd('unsupported');
void speechStop() {}

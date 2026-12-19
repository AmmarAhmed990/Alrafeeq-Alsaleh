// خارج الويب: لا زر ميكروفون (ميكروفون لوحة المفاتيح يكفي في التطبيق).
bool recSupported() => false;
Future<String> recStart() async => 'error';
Future<String> recStop() async => '';
Future<String> recWait() async => '';

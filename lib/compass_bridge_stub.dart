// خارج الويب: البوصلة من flutter_compass.
bool compassNeedsPermission() => false;
Future<bool> compassRequest() async => false;
void compassStart(void Function(double) onHeading) {}
void compassStop() {}

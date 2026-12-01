import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';

/// يفتح رسالة جديدة إلى بريد التواصل في Gmail.
/// على الويب يفتح صفحة الكتابة في Gmail مباشرة، وعلى الجوال يفتح تطبيق البريد (Gmail).
Future<bool> openContactEmail({String subject = ''}) async {
  final s = Uri.encodeComponent(subject);
  if (kIsWeb) {
    return launchUrl(
      Uri.parse('https://mail.google.com/mail/?view=cm&fs=1&to=$contactEmail&su=$s'),
      mode: LaunchMode.externalApplication,
    );
  }
  final ok = await launchUrl(
    Uri.parse('mailto:$contactEmail?subject=$s'),
    mode: LaunchMode.externalApplication,
  );
  if (ok) return true;
  return launchUrl(
    Uri.parse('https://mail.google.com/mail/?view=cm&fs=1&to=$contactEmail&su=$s'),
    mode: LaunchMode.externalApplication,
  );
}

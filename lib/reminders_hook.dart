import 'package:shared_preferences/shared_preferences.dart';

/// من يعيد جدولة التذكيرات عند تغيير المدينة أو اللغة:
/// Notifier.apply في التطبيق (main.dart)، وDesktopNotifier.apply في نسخة الكمبيوتر (main_desktop.dart).
Future<void> Function(SharedPreferences) rescheduleReminders = (_) async {};

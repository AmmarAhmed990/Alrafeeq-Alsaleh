import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'i18n.dart';
import 'prayer_core.dart';

/// تنبيهات الصلاة في نسخة الكمبيوتر (ويندوز) فقط، ولا تنبيهات غيرها.
/// ويندوز نفسه يحفظ المواعيد ويعرضها، فتصل والتطبيق مغلق ما دام الجهاز يعمل.
/// تُجدول لـ [days] يوماً، وتتجدد عند فتح التطبيق.
class DesktopNotifier {
  static const beforeOn = 'd_before_on', atOn = 'd_at_on';
  static const days = 30;
  static const _welcomed = 'd_welcomed';

  /// معرّف التطبيق في ويندوز: نفسه في tools/windows_installer.iss.
  static const appId = 'Alrafeeq.Alsaleh.Prayer';
  static const _guid = '6f0b7c1e-3a52-4d0e-9c58-2f6a1f0f7b41';

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static int _gen = 0;

  static Future<bool> _init() async {
    if (_ready) return true;
    if (kIsWeb) return false;
    tzdata.initializeTimeZones();
    final dir = File(Platform.resolvedExecutable).parent.path;
    _ready = await _plugin.initialize(InitializationSettings(
          windows: WindowsInitializationSettings(
            appName: 'الرفيق الصالح',
            appUserModelId: appId,
            guid: _guid,
            iconPath: '$dir\\data\\flutter_assets\\assets\\icon\\icon.png',
          ),
        )) ??
        false;
    return _ready;
  }

  /// يحذف كل التنبيهات المجدولة (يستدعيه مزيل البرنامج عبر ‎--clear).
  static Future<void> clear() async {
    if (await _init()) await _plugin.cancelAll();
  }

  /// يعيد جدولة التنبيهات. يرجع false إذا تعذّر تشغيلها في الجهاز.
  static Future<bool> apply(SharedPreferences p) async {
    final gen = ++_gen; // استدعاء أحدث يوقف الأقدم، فلا تتكرر المواعيد
    try {
      if (!await _init()) return false;
      if (gen != _gen) return true;
      await _plugin.cancelAll();
      final before = p.getBool(beforeOn) ?? true, at = p.getBool(atOn) ?? true;
      if (!hasLocation(p) || (!before && !at)) return true;
      // ضروري: ويندوز يتجاهل التنبيهات المجدولة لبرنامج لم يعرض أي تنبيه مباشر من قبل.
      if (!(p.getBool(_welcomed) ?? false)) {
        await _plugin.show(9998, tr('تنبيهات الصلاة مفعّلة'), tr('تصلك تنبيهات الصلوات الخمس على هذا الجهاز.'),
            const NotificationDetails(windows: WindowsNotificationDetails()));
        await p.setBool(_welcomed, true);
      }
      final now = DateTime.now();
      for (var d = 0; d < days; d++) {
        final times = fivePrayers(prayerTimesFor(p, DateTime(now.year, now.month, now.day + d))!);
        for (var i = 0; i < 5; i++) {
          final name = tr(prayerNames[i]);
          if (before) {
            await _once(d * 10 + i, trf('اقتربت صلاة {0}', [name]), trf('بعد ١٠ دقائق يُؤذَّن لصلاة {0}.', [name]),
                times[i].subtract(const Duration(minutes: 10)));
          }
          if (at) {
            await _once(d * 10 + 5 + i, trf('صلاة {0}', [name]), trf('دخل وقت صلاة {0}.', [name]), times[i]);
          }
        }
        // نترك الواجهة تتحرك بين كل يوم والآخر
        await Future<void>.delayed(Duration.zero);
        if (gen != _gen) return true;
      }
      final last = DateTime(now.year, now.month, now.day + days, 12);
      await _once(9999, tr('مواقيت الصلاة'), tr('تتجدد تنبيهات الصلاة لشهر جديد عند فتح التطبيق.'), last);
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _once(int id, String title, String body, DateTime at) async {
    if (!at.isAfter(DateTime.now().add(const Duration(seconds: 5)))) return;
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(at, tz.UTC), // لحظة مطلقة، فلا يؤثر التوقيت الصيفي
      const NotificationDetails(windows: WindowsNotificationDetails(duration: WindowsNotificationDuration.long)),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }
}

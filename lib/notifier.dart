import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'i18n.dart';

/// أرقام التنبيهات.
class NId {
  static const wird = 1, mulk = 2, morning = 3, evening = 4;
}

/// مفاتيح الإعدادات في prefs.
class NKey {
  static const wirdOn = 'n_wird_on', wirdH = 'n_wird_h', wirdM = 'n_wird_m';
  static const mulkOn = 'n_mulk_on', mulkH = 'n_mulk_h', mulkM = 'n_mulk_m';
  static const amOn = 'n_am_on', pmOn = 'n_pm_on';
}

class Notifier {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      final off = DateTime.now().timeZoneOffset.inMilliseconds;
      var loc = tz.UTC;
      for (final l in tz.timeZoneDatabase.locations.values) {
        if (l.currentTimeZone.offset == off) {
          loc = l;
          break;
        }
      }
      tz.setLocalLocation(loc);
      await _plugin.initialize(InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ));
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  static Future<bool> askPermission() async {
    if (!_ready) return false;
    try {
      final a = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await a?.requestNotificationsPermission() ?? true;
    } catch (_) {
      return false;
    }
  }

  static tz.TZDateTime _next(int h, int m) {
    final now = tz.TZDateTime.now(tz.local);
    var d = tz.TZDateTime(tz.local, now.year, now.month, now.day, h, m);
    if (!d.isAfter(now)) d = d.add(Duration(days: 1));
    return d;
  }

  static Future<void> _daily(int id, String title, String body, int h, int m) {
    return _plugin.zonedSchedule(
      id,
      title,
      body,
      _next(h, m),
      NotificationDetails(
        android: AndroidNotificationDetails(
          'reminders',
          tr('التذكيرات'),
          channelDescription: tr('تذكير الورد والأذكار وسورة الملك'),
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  /// يعيد جدولة كل التنبيهات حسب الإعدادات المحفوظة.
  static Future<void> apply(SharedPreferences p) async {
    await init();
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      if (p.getBool(NKey.wirdOn) ?? false) {
        await _daily(NId.wird, tr('وردك اليومي'), tr('حان وقت وردك. أحب الأعمال إلى الله أدومها وإن قلّ.'),
            p.getInt(NKey.wirdH) ?? 20, p.getInt(NKey.wirdM) ?? 0);
      }
      if (p.getBool(NKey.mulkOn) ?? false) {
        await _daily(NId.mulk, tr('سورة الملك'), tr('لا تنسَ قراءة سورة الملك.'),
            p.getInt(NKey.mulkH) ?? 21, p.getInt(NKey.mulkM) ?? 0);
      }
      if (p.getBool(NKey.amOn) ?? true) {
        await _daily(NId.morning, tr('أذكار الصباح'), tr('حان وقت أذكار الصباح.'), 7, 0);
      }
      if (p.getBool(NKey.pmOn) ?? true) {
        await _daily(NId.evening, tr('أذكار المساء'), tr('حان وقت أذكار المساء.'), 19, 0);
      }
    } catch (_) {}
  }
}

String fmtTime(BuildContext c, int h, int m) =>
    TimeOfDay(hour: h, minute: m).format(c);

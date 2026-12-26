import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'calendar.dart';
import 'data.dart';
import 'i18n.dart';
import 'notifier_keys.dart';
import 'prayer.dart';
import 'seasons.dart';
import 'task_reminders.dart';
import 'web_push.dart';

export 'notifier_keys.dart';

/// أرقام التنبيهات.
class NId {
  static const wird = 1, mulk = 2, morning = 3, evening = 4, comeback = 5, witr = 8;
  static const seasonBase = 100; // ١٠٠–١٩٩: الاثنين والخميس والأيام البيض وعشر ذي الحجة
  static const hawqalaBase = 200; // ٢٠٠ + الساعة: منبه الحوقلة
  static const prayerBase = 300; // ٣٠٠–٣٣٤: قبل الأذان بعشر دقائق (٧ أيام × ٥ صلوات)
  static const aduaBase = 400; // ٤٠٠–٤٣٤: الدعاء بين الأذان والإقامة
  static const eventBase = 500; // ٥٠٠–٥٢٩: مواعيد التقويم (أقرب ٣٠ موعداً)
  static const taskBase = 600, taskMax = 40; // ٦٠٠–٦٣٩: المهام التي لم تكتمل
}

/// خيارات منبه الحوقلة بالساعات.
const hawqalaIntervals = [1, 3, 6, 12, 24];

/// ساعات منبه الحوقلة خلال اليوم: تبدأ ٩ صباحاً وتتكرر كل [every] ساعة،
/// ولا تصل في ساعات النوم (من ١٢ ليلاً إلى ٧ صباحاً).
List<int> hawqalaHours(int every) {
  final e = hawqalaIntervals.contains(every) ? every : 3;
  final out = <int>{};
  for (var k = 0; k < 24; k += e) {
    final h = (9 + k) % 24;
    if (h >= 7) out.add(h);
  }
  return out.toList()..sort();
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

  /// في الويب: بدل الجدولة على الجهاز تُجمع المواعيد (لـ ١٠ أيام) وتُرفع للخادم (WebPush.sync).
  static List<Map<String, String>>? _collect;
  static const _webDays = 10;

  static void _add(DateTime at, String title, String body) {
    final now = DateTime.now();
    if (at.isAfter(now) && at.isBefore(now.add(const Duration(days: _webDays)))) {
      _collect!.add({'at': at.toUtc().toIso8601String(), 'title': title, 'body': body});
    }
  }

  static tz.TZDateTime _next(int h, int m) {
    final now = tz.TZDateTime.now(tz.local);
    var d = tz.TZDateTime(tz.local, now.year, now.month, now.day, h, m);
    if (!d.isAfter(now)) d = d.add(Duration(days: 1));
    return d;
  }

  static NotificationDetails get _details => NotificationDetails(
        android: AndroidNotificationDetails(
          'reminders',
          tr('التذكيرات'),
          channelDescription: tr('تذكير الورد والأذكار وسورة الملك'),
          importance: Importance.high,
          priority: Priority.high,
        ),
      );

  /// تنبيه مرة واحدة في وقت محدد (إن كان في المستقبل).
  static Future<void> _once(int id, String title, String body, DateTime at, {bool exact = false}) async {
    if (_collect != null) return _add(at, title, body);
    final t = tz.TZDateTime(tz.local, at.year, at.month, at.day, at.hour, at.minute);
    if (!t.isAfter(tz.TZDateTime.now(tz.local))) return;
    if (exact) {
      // تنبيهات الصلاة بالدقيقة إن سمح الجهاز، وإلا تنبيه غير دقيق
      try {
        await _plugin.zonedSchedule(id, title, body, t, _details,
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle);
        return;
      } catch (_) {}
    }
    await _plugin.zonedSchedule(id, title, body, t, _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle);
  }

  static Future<void> _daily(int id, String title, String body, int h, int m) async {
    if (_collect != null) {
      final n = DateTime.now();
      for (var d = 0; d <= _webDays; d++) {
        _add(DateTime(n.year, n.month, n.day + d, h, m), title, body);
      }
      return;
    }
    await _plugin.zonedSchedule(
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

  // الجدولة واحدة بعد الأخرى، والطلبات المتتالية قبل أن يبدأ دورها تُنفَّذ مرة واحدة.
  static Future<void> _tail = Future.value();
  static Future<void>? _allWaiting, _tasksWaiting;

  /// يعيد جدولة كل التنبيهات حسب الإعدادات المحفوظة.
  static Future<void> apply(SharedPreferences p) => _allWaiting ??= _tail = _tail.then((_) {
        _allWaiting = null;
        return _applyAll(p);
      }).catchError((_) {});

  /// تغيّرت المهام: يعيد جدولة تذكيراتها (في الويب يُرفع الجدول كله).
  static Future<void> tasksChanged(SharedPreferences p) => kIsWeb
      ? apply(p)
      : _tasksWaiting ??= _tail = _tail.then((_) async {
          _tasksWaiting = null;
          await init();
          if (!_ready) return;
          for (var i = 0; i < NId.taskMax; i++) {
            await _plugin.cancel(NId.taskBase + i);
          }
          await _tasks(p);
        }).catchError((_) {});

  /// المهام التي لم تكتمل: مرتان لكل مهمة، في وقتها المناسب.
  static Future<void> _tasks(SharedPreferences p) async {
    if (!(p.getBool(NKey.tasksOn) ?? true)) return;
    for (final (i, r) in taskReminders(p).take(NId.taskMax).indexed) {
      final shown = r.titles.take(4).join(isEn ? ', ' : '، ');
      final more = r.titles.length - 4;
      await _once(NId.taskBase + i, r.tomorrow ? tr('من مهامك غداً') : tr('بقي من مهامك اليوم'),
          more > 0 ? trf('{0}، وغيرها ({1})', [shown, arNum(more)]) : shown, r.at);
    }
  }

  static Future<void> _applyAll(SharedPreferences p) async {
    if (kIsWeb) {
      _collect = [];
    } else {
      await init();
      if (!_ready) return;
    }
    try {
      if (!kIsWeb) await _plugin.cancelAll();
      if (p.getBool(NKey.wirdOn) ?? false) {
        await _daily(NId.wird, tr('وردك اليومي'), tr('تذكير بوردك اليومي. أحب الأعمال إلى الله أدومها وإن قلّ.'),
            p.getInt(NKey.wirdH) ?? 20, p.getInt(NKey.wirdM) ?? 0);
      }
      if (p.getBool(NKey.mulkOn) ?? false) {
        await _daily(NId.mulk, tr('سورة الملك'), tr('تذكير بقراءة سورة الملك.'),
            p.getInt(NKey.mulkH) ?? 21, p.getInt(NKey.mulkM) ?? 0);
      }
      if (p.getBool(NKey.amOn) ?? true) {
        await _daily(NId.morning, tr('أذكار الصباح'), tr('تذكير بأذكار الصباح.'),
            p.getInt(NKey.amH) ?? 7, p.getInt(NKey.amM) ?? 0);
      }
      if (p.getBool(NKey.pmOn) ?? true) {
        await _daily(NId.evening, tr('أذكار المساء'), tr('تذكير بأذكار المساء.'),
            p.getInt(NKey.pmH) ?? 19, p.getInt(NKey.pmM) ?? 0);
      }
      if (p.getBool(NKey.witrOn) ?? false) {
        await _daily(NId.witr, tr('صلاة الوتر'), tr('تذكير بصلاة الوتر قبل النوم، ولو ركعة واحدة.'),
            p.getInt(NKey.witrH) ?? 22, p.getInt(NKey.witrM) ?? 0);
      }
      if (p.getBool(NKey.hqOn) ?? false) {
        for (final h in hawqalaHours(p.getInt(NKey.hqEvery) ?? 3)) {
          await _daily(NId.hawqalaBase + h, tr('لا حول ولا قوة إلا بالله'),
              tr('كنز من كنوز الجنة.'), h, 0);
        }
      }
      // مواقيت الصلاة: لسبعة أيام قادمة، وتُجدَّد كلما فُتح التطبيق
      if (hasLocation(p)) {
        final ptOn = p.getBool(NKey.ptOn) ?? true, aduaOn = p.getBool(NKey.aduaOn) ?? true;
        final now = DateTime.now();
        for (var d = 0; d < 7 && (ptOn || aduaOn); d++) {
          final t = prayerTimesFor(p, now.add(Duration(days: d)));
          if (t == null) break;
          final times = fivePrayers(t);
          for (var i = 0; i < 5; i++) {
            final name = tr(prayerNames[i]);
            if (ptOn) {
              await _once(NId.prayerBase + d * 5 + i, trf('اقتربت صلاة {0}', [name]),
                  trf('بعد ١٠ دقائق يُؤذَّن لصلاة {0}.', [name]),
                  times[i].subtract(const Duration(minutes: 10)), exact: true);
            }
            if (aduaOn) {
              await _once(NId.aduaBase + d * 5 + i, tr('الدعاء بين الأذان والإقامة'),
                  tr('الدعاء لا يُرد بين الأذان والإقامة.'),
                  times[i].add(const Duration(minutes: 2)), exact: true);
            }
          }
        }
      }
      // السنن والمواسم: تنبيه في الليلة السابقة الساعة ٨ مساءً (لا صيام في رمضان والأعياد وأيام التشريق)
      if (p.getBool(NKey.sunnahOn) ?? true) {
        var id = NId.seasonBase;
        for (final e in upcomingSeasons(days: 60)) {
          await _once(id++, tr(e.title), tr(e.body), DateTime(e.date.year, e.date.month, e.date.day - 1, 20));
        }
      }
      await _tasks(p);
      // مواعيد التقويم: يوم الموعد أو قبله بيوم، في الوقت الذي اختاره المستخدم.
      var eid = NId.eventBase;
      for (final e in upcomingEvents(p).where((e) => e['r'] == 'day' || e['r'] == 'before').take(30)) {
        final d = parseKey('${e['date']}');
        final before = e['r'] == 'before';
        final at = DateTime(d.year, d.month, d.day - (before ? 1 : 0), (e['h'] as int?) ?? 8, (e['m'] as int?) ?? 0);
        final kind = tr(eventKindNames['${e['k']}'] ?? 'موعد');
        await _once(eid++, '$kind: ${e['t']}', before ? tr('تذكير بموعدك غداً.') : tr('تذكير بموعدك اليوم.'), at);
      }
      // التشجيع: إذا انقطع عن ورده الشخصي يومين متتاليين
      final ppd = p.getInt('pw_ppd');
      if (ppd != null) {
        final days = [...(p.getStringList('pw_done') ?? const <String>[])]..sort();
        final base = days.isNotEmpty ? days.last : (p.getString('pw_start') ?? '');
        if (base.isNotEmpty) {
          final parts = base.split('-').map(int.parse).toList();
          final at = DateTime(parts[0], parts[1], parts[2] + 3, 18);
          await _once(NId.comeback, tr('رفيق'),
              tr('اشتقنا لك. مضى يومان بدون ورد، وصفحة واحدة تكفي للعودة.'), at);
        }
      }
    } catch (_) {}
    if (kIsWeb) {
      final items = _collect!;
      _collect = null;
      await WebPush.sync(items);
    }
  }
}

String fmtTime(BuildContext c, int h, int m) =>
    arText(TimeOfDay(hour: h, minute: m).format(c));

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';

/// مهام يومية متكررة لكل مستخدم على حدة (ليست افتراضية للجميع).
/// prefs 'daily_tasks': قائمة عناوين (تُزامن مع الحساب). كل يوم من الساعة ٦ صباحاً تُضاف
/// إلى 'tasks' غير منجزة، وتُحذف نسخ الأيام السابقة. 'daily_tasks_day' آخر يوم أُضيفت فيه.
const _key = 'daily_tasks', _dayKey = 'daily_tasks_day', _hourKey = 'daily_tasks_hour';
const dailyStartHour = 6; // الافتراضي

/// الساعة التي تُضاف فيها المهام اليومية (يختارها المستخدم عبر رفيق).
int dailyHour(SharedPreferences p) => (p.getInt(_hourKey) ?? dailyStartHour).clamp(0, 23);

List<String> dailyTasks(SharedPreferences p) {
  try {
    return [for (final e in jsonDecode(p.getString(_key) ?? '[]') as List) '$e'];
  } catch (_) {
    return const [];
  }
}

/// معرّف ثابت لكل مهمة يومية في يومها، حتى لا تتكرر عند المزامنة.
int _id(String day, int i) => int.parse('9${day.replaceAll('-', '')}$i');

/// يُستدعى عند فتح التطبيق وبعد سحب بيانات الحساب. يرجع true إذا تغيّرت المهام.
Future<bool> ensureDailyTasks(SharedPreferences p, {bool now = false}) async {
  final titles = dailyTasks(p);
  List<Map<String, dynamic>> tasks;
  try {
    tasks = [for (final e in jsonDecode(p.getString('tasks') ?? '[]') as List) Map<String, dynamic>.from(e as Map)];
  } catch (_) {
    tasks = [];
  }
  final t0 = DateTime.now();
  final today = dateKey(t0);
  var changed = false;
  // نسخ الأيام السابقة تُحذف (منجزة أو لا)، وتبقى مهام اليوم
  final before = tasks.length;
  tasks.removeWhere((t) => t['daily'] != null && t['daily'] != today);
  changed = tasks.length != before;
  if (titles.isNotEmpty && (now || t0.hour >= dailyHour(p)) && p.getString(_dayKey) != today) {
    final ids = {for (final t in tasks) '${t['id']}'};
    for (var i = titles.length - 1; i >= 0; i--) {
      final id = _id(today, i);
      if (!ids.contains('$id')) {
        tasks.insert(0, {'id': id, 't': titles[i], 'd': false, 'daily': today});
        changed = true;
      }
    }
    await p.setString(_dayKey, today);
  }
  if (changed) await p.setString('tasks', jsonEncode(tasks));
  return changed;
}

/// أداة رفيق daily_tasks: add / remove / list. ترجع نصاً للنموذج.
Future<String> manageDailyTasks(SharedPreferences p, String action, {String? title, int? hour}) async {
  final list = dailyTasks(p);
  final t = (title ?? '').trim();
  if (hour != null && hour >= 0 && hour <= 23) await p.setInt(_hourKey, hour);
  switch (action) {
    case 'add':
      if (t.isEmpty) return 'error: title required';
      if (list.length >= 10) return 'error: max 10 daily tasks';
      if (!list.contains(t)) list.add(t.length > 80 ? t.substring(0, 80) : t);
      await p.setString(_key, jsonEncode(list));
      // تظهر اليوم فوراً (حتى قبل ساعتها)، ثم كل يوم في ساعتها
      await p.remove(_dayKey);
      await ensureDailyTasks(p, now: true);
      break;
    case 'remove':
      list.removeWhere((x) => x == t || (t.isNotEmpty && x.contains(t)));
      await p.setString(_key, jsonEncode(list));
      break;
    case 'list':
      break;
    default:
      return 'error: unknown action';
  }
  return jsonEncode({'daily_tasks': list, 'hour': dailyHour(p)});
}

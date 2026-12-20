import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';

/// مهام يومية متكررة لكل مستخدم على حدة (ليست افتراضية للجميع).
/// prefs 'daily_tasks': قائمة عناوين (تُزامن مع الحساب). كل يوم من الساعة ٦ صباحاً تُضاف
/// إلى 'tasks' غير منجزة، وتُحذف نسخ الأيام السابقة. 'daily_tasks_day' آخر يوم أُضيفت فيه.
const _key = 'daily_tasks', _dayKey = 'daily_tasks_day';
const dailyStartHour = 6;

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
Future<bool> ensureDailyTasks(SharedPreferences p) async {
  final titles = dailyTasks(p);
  List<Map<String, dynamic>> tasks;
  try {
    tasks = [for (final e in jsonDecode(p.getString('tasks') ?? '[]') as List) Map<String, dynamic>.from(e as Map)];
  } catch (_) {
    tasks = [];
  }
  final now = DateTime.now();
  final today = dateKey(now);
  var changed = false;
  // نسخ الأيام السابقة تُحذف (منجزة أو لا)، وتبقى مهام اليوم
  final before = tasks.length;
  tasks.removeWhere((t) => t['daily'] != null && t['daily'] != today);
  changed = tasks.length != before;
  if (titles.isNotEmpty && now.hour >= dailyStartHour && p.getString(_dayKey) != today) {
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

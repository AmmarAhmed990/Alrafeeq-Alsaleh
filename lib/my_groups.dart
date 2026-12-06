import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'i18n.dart';
import 'responsive.dart';

/// مجموعات المستخدم: قائمة رموز في prefs ('groups')، والمجموعة المفتوحة في 'last'.
/// يمكن للمستخدم أن يكون عضواً أو مضيفاً في أكثر من مجموعة.
List<String> savedGroups(SharedPreferences p) {
  final l = [...(p.getStringList('groups') ?? const <String>[])];
  final last = p.getString('last');
  if (last != null && !l.contains(last)) l.insert(0, last); // ترحيل من الإصدار القديم (مجموعة واحدة)
  return l;
}

Future<void> saveGroups(SharedPreferences p, List<String> l) => p.setStringList('groups', l);

/// يضيف المجموعات التي المستخدم عضو أو مضيف فيها على الخادم (مفيد عند الدخول من جهاز جديد).
Future<List<String>> discoverGroups(SharedPreferences p) async {
  final l = savedGroups(p);
  try {
    final sb = Supabase.instance.client;
    final uid = sb.auth.currentUser?.id;
    if (uid == null) return l;
    final mem = await sb.from('members').select('group_code').eq('user_id', uid);
    final own = await sb.from('groups').select('code').eq('owner_id', uid);
    for (final r in [...mem.map((e) => '${e['group_code']}'), ...own.map((e) => '${e['code']}')]) {
      if (!l.contains(r)) l.add(r);
    }
    await saveGroups(p, l);
  } catch (_) {}
  return l;
}

/// أسماء المجموعات (لمن يملك صلاحية القراءة: عضو أو مضيف). غير ذلك يظهر الرمز.
Future<Map<String, String>> groupNames(List<String> codes) async {
  if (codes.isEmpty) return {};
  try {
    final rows = await Supabase.instance.client.from('groups').select('code,name').inFilter('code', codes);
    return {for (final r in rows) '${r['code']}': '${r['name']}'};
  } catch (_) {
    return {};
  }
}

/// شريط التبديل بين المجموعات + زر «مجموعة جديدة أو انضمام».
class GroupSwitcher extends StatelessWidget {
  final List<String> codes;
  final Map<String, String> names;
  final String current;
  final ValueChanged<String> onSwitch;
  final VoidCallback onAdd;
  const GroupSwitcher({
    super.key,
    required this.codes,
    required this.names,
    required this.current,
    required this.onSwitch,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final c in codes)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ChoiceChip(
              avatar: Icon(Icons.groups, size: 18, color: c == current ? cs.onPrimary : cs.primary),
              label: Text(names[c] ?? c),
              selected: c == current,
              selectedColor: cs.primary,
              labelStyle: TextStyle(
                color: c == current ? cs.onPrimary : cs.onSurface,
                fontWeight: c == current ? FontWeight.w700 : FontWeight.w500,
              ),
              showCheckmark: false,
              onSelected: (_) => onSwitch(c),
            ),
          ),
        ActionChip(
          avatar: Icon(Icons.add, size: 18, color: cs.primary),
          label: Text(tr('مجموعة جديدة أو انضمام')),
          backgroundColor: cardColor(context),
          onPressed: onAdd,
        ),
      ]),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'calendar.dart';
import 'data.dart';
import 'i18n.dart';
import 'progress.dart';
import 'responsive.dart';
import 'screens/adhkar_screen.dart';
import 'screens/hadith_screen.dart';

/// سطر حالة المجموعة داخل بطاقة الورد: «مجموعة كذا: ٥ من ٨ أنهوا وردهم» وزر «أنهيت وردي».
/// لا يظهر شيء إذا لم يكن المستخدم في مجموعة.
class GroupToday extends StatefulWidget {
  final SharedPreferences prefs;
  final VoidCallback onOpen;
  const GroupToday({super.key, required this.prefs, required this.onOpen});

  @override
  State<GroupToday> createState() => _GroupTodayState();
}

class _GroupTodayState extends State<GroupToday> {
  String? code, name;
  int total = 0, done = 0;
  bool mineDone = false, busy = false;
  Map<String, dynamic>? info;

  String get today => dateKey(DateTime.now());

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = widget.prefs.getString('last');
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (c == null || uid == null) return;
    try {
      final sb = Supabase.instance.client;
      final [gs, mem, comps] = await Future.wait([
        sb.from('groups').select().eq('code', c),
        sb.from('members').select('user_id').eq('group_code', c),
        sb.from('completions').select('user_id').eq('group_code', c).eq('day', today),
      ]);
      if (gs.isEmpty) return; // ليس عضواً (أو الطلب ما زال بانتظار الموافقة)
      final g = gs.first;
      final ids = {for (final m in mem) '${m['user_id']}'};
      final doneIds = {for (final x in comps) '${x['user_id']}'}..retainAll(ids);
      if (!mounted) return;
      setState(() {
        code = c;
        name = '${g['name']}';
        total = ids.length;
        done = doneIds.length;
        mineDone = doneIds.contains(uid);
        info = {
          'pagesPerDay': g['pages_per_day'],
          'startDate': g['start_date'],
          'totalPages': g['total_pages'] ?? 604,
        };
      });
    } catch (_) {}
  }

  Future<void> _markDone() async {
    final c = code, uid = Supabase.instance.client.auth.currentUser?.id;
    if (c == null || uid == null || busy) return;
    setState(() => busy = true);
    try {
      await Supabase.instance.client.from('completions').upsert(
        {'group_code': c, 'user_id': uid, 'day': today},
        onConflict: 'group_code,user_id,day',
        ignoreDuplicates: true,
      );
      final pl = info == null ? null : planFor(info!, today);
      if (pl != null) await logPages(widget.prefs, pl.to - pl.from + 1);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('تقبل الله، تم تسجيل وردك'))));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('ما انحفظ. جرّب مرة ثانية.'))));
      }
    }
    busy = false;
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (code == null) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(Icons.groups, color: cs.onPrimaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              onTap: widget.onOpen,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w500, color: cs.onPrimaryContainer)),
                Text(trf('{0} من {1} أنهوا وردهم اليوم', [arNum(done), arNum(total)]),
                    style: TextStyle(fontSize: 13, color: cs.onPrimaryContainer)),
              ]),
            ),
          ),
          mineDone
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.check_circle, color: cs.primary, size: 20),
                    const SizedBox(width: 4),
                    Text(tr('أنهيت'), style: TextStyle(color: cs.primary, fontWeight: FontWeight.w500)),
                  ]),
                )
              : FilledButton(
                  onPressed: busy ? null : _markDone,
                  child: Text(tr('أنهيت وردي')),
                ),
        ]),
      ),
    );
  }
}

/// آية اليوم أو حديث اليوم: بطاقة واحدة تتناوب يوماً بيوم.
class InspirationCard extends StatelessWidget {
  const InspirationCard({super.key});

  @override
  Widget build(BuildContext context) {
    final n = DateTime.now();
    final day = DateTime(n.year, n.month, n.day).difference(DateTime(2024)).inDays;
    return day.isEven ? const AyahOfDayCard() : const HadithOfDayCard();
  }
}

/// صف اختصارات صغير: التقويم، الأذكار، الأحاديث (أهدافي من عنوان «يومي وأهدافي»، والقبلة من بطاقة المواقيت).
class ShortcutsRow extends StatelessWidget {
  final SharedPreferences prefs;
  final VoidCallback? onReturn;
  const ShortcutsRow({super.key, required this.prefs, this.onReturn});

  @override
  Widget build(BuildContext context) {
    Future<void> go(Widget page) async {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
      onReturn?.call();
    }

    final items = <(IconData, String, VoidCallback)>[
      (Icons.calendar_month_outlined, 'التقويم', () => go(CalendarScreen(prefs: prefs))),
      (Icons.auto_stories_outlined, 'الأذكار', () => go(const AdhkarListScreen())),
      (Icons.format_quote_rounded, 'الأحاديث', () => go(const HadithTopicsScreen())),
    ];
    return Row(children: [
      for (final (i, (icon, label, onTap)) in items.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              backgroundColor: cardColor(context),
            ),
            onPressed: onTap,
            icon: Icon(icon, size: 20),
            label: Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ],
    ]);
  }
}

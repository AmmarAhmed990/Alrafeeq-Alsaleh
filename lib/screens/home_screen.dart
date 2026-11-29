import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data.dart';
import '../responsive.dart';
import '../widgets.dart';
import 'reader_screen.dart';

/// الصفحة الرئيسية: تقدم الورد اليومي + المهام.
class HomeScreen extends StatefulWidget {
  final SharedPreferences prefs;
  final VoidCallback onGoAccount;
  const HomeScreen({super.key, required this.prefs, required this.onGoAccount});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final taskC = TextEditingController();
  SharedPreferences get p => widget.prefs;
  String get today => dateKey(DateTime.now());

  List<Map<String, dynamic>> _tasks = [];

  @override
  void initState() {
    super.initState();
    try {
      final raw = p.getString('tasks');
      if (raw != null) {
        _tasks = [for (final e in jsonDecode(raw) as List) Map<String, dynamic>.from(e as Map)];
      }
    } catch (_) {
      _tasks = [];
    }
  }

  @override
  void dispose() {
    taskC.dispose();
    super.dispose();
  }

  Future<void> _saveTasks() async {
    await p.setString('tasks', jsonEncode(_tasks));
    if (mounted) setState(() {});
  }

  void _addTask() {
    final t = clip(taskC.text.trim(), 80);
    if (t.isEmpty) return;
    _tasks.insert(0, {'id': DateTime.now().microsecondsSinceEpoch, 't': t, 'd': false});
    taskC.clear();
    _saveTasks();
  }

  // ---- الورد الشخصي ----
  List<String> get doneDays => p.getStringList('pw_done') ?? [];

  int _streak() {
    final days = doneDays.toSet();
    var k = days.contains(today) ? today : addDays(today, -1);
    var n = 0;
    while (days.contains(k)) {
      n++;
      k = addDays(k, -1);
    }
    return n;
  }

  Future<void> _markDone() async {
    final l = [...doneDays];
    if (!l.contains(today)) l.add(today);
    await p.setStringList('pw_done', l);
    if (mounted) setState(() {});
  }

  Widget _wirdCard() {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final ppd = p.getInt('pw_ppd');
    if (ppd == null) {
      return Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('وردك اليومي', style: tt.titleMedium),
          const SizedBox(height: 8),
          const Text('اختر عدد الصفحات التي تريد قراءتها كل يوم لنتابع تقدمك.'),
          const SizedBox(height: 12),
          FilledButton(onPressed: widget.onGoAccount, child: const Text('حدد وردك')),
        ]),
      );
    }
    final start = p.getString('pw_start') ?? today;
    final pl = planFor({'startDate': start, 'pagesPerDay': ppd, 'totalPages': 604}, today);
    final done = doneDays.contains(today);
    final daysDone = doneDays.length;
    final pagesRead = (daysDone * ppd).clamp(0, 604);
    final frac = pagesRead / 604;
    final active = pl != null && pl.state == PlanState.active;
    final pct = (frac * 100).round();
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('تقدمك في وردك', style: tt.titleMedium),
        const SizedBox(height: 16),
        Row(children: [
          Semantics(
            label: 'أنجزت ${arNum(pct)} بالمئة من الختمة',
            child: SizedBox(
              width: 104,
              height: 104,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox(
                  width: 104,
                  height: 104,
                  child: CircularProgressIndicator(
                    value: frac,
                    strokeWidth: 10,
                    strokeCap: StrokeCap.round,
                    backgroundColor: cs.primaryContainer,
                  ),
                ),
                Text('${arNum(pct)}٪',
                    style: tt.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              ]),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('ورد اليوم', style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
              const SizedBox(height: 4),
              Text(
                active ? 'صفحة ${arNum(pl.from)} إلى ${arNum(pl.to)}' : 'لا يوجد ورد اليوم',
                style: tt.titleMedium?.copyWith(color: cs.primary, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Icon(done ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 20, color: done ? cs.primary : cs.outline),
                const SizedBox(width: 6),
                Text(done ? 'أنهيت وردك اليوم' : 'لم تنهِ ورد اليوم بعد'),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          _stat(Icons.local_fire_department_outlined, arNum(_streak()), 'أيام متتالية'),
          const SizedBox(width: 8),
          _stat(Icons.event_available_outlined, arNum(daysDone), 'أيام الإنجاز'),
          const SizedBox(width: 8),
          _stat(Icons.auto_stories_outlined, arNum(pagesRead), 'صفحة مقروءة'),
        ]),
        if (active) ...[
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => ReaderScreen(
                  from: pl.from,
                  to: pl.to,
                  alreadyDone: done,
                  onMarkDone: _markDone,
                  prefs: p,
                ),
              ));
              if (mounted) setState(() {});
            },
            icon: Icon(done ? Icons.check : Icons.menu_book),
            label: Text(done ? 'راجع وردك' : 'اقرأ وردك'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
        ],
      ]),
    );
  }

  Widget _stat(IconData icon, String value, String label) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
        decoration: BoxDecoration(
          color: cs.primaryContainer.withOpacity(0.6),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(children: [
          Icon(icon, size: 22, color: cs.primary),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
        ]),
      ),
    );
  }

  Widget _tasksCard() {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final doneN = _tasks.where((t) => t['d'] == true).length;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('المهام', style: tt.titleMedium)),
          if (_tasks.isNotEmpty) Text('${arNum(doneN)} من ${arNum(_tasks.length)}'),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: TextField(
              controller: taskC,
              maxLength: 80,
              onSubmitted: (_) => _addTask(),
              decoration: const InputDecoration(
                hintText: 'أضف مهمة',
                border: OutlineInputBorder(),
                counterText: '',
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(onPressed: _addTask, icon: const Icon(Icons.add)),
        ]),
        if (_tasks.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text('لا توجد مهام. أضف أول مهمة.',
                style: TextStyle(color: cs.onSurfaceVariant)),
          ),
        for (final t in _tasks)
          CheckboxListTile(
            key: ValueKey(t['id']),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: t['d'] == true,
            onChanged: (v) {
              t['d'] = v == true;
              _saveTasks();
            },
            title: Text(
              '${t['t']}',
              style: TextStyle(
                decoration: t['d'] == true ? TextDecoration.lineThrough : null,
                color: t['d'] == true ? cs.onSurfaceVariant : null,
              ),
            ),
            secondary: IconButton(
              tooltip: 'حذف',
              icon: const Icon(Icons.delete_outline),
              onPressed: () {
                _tasks.remove(t);
                _saveTasks();
              },
            ),
          ),
        if (doneN > 0)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () {
                _tasks.removeWhere((t) => t['d'] == true);
                _saveTasks();
              },
              child: const Text('حذف المنجزة'),
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final name = p.getString('name') ?? '';
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: PageColumn(
        maxWidth: 760,
        twoColumn: true,
        span: 1,
        children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: softShadow(),
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: const [Color(0xFF1B4332), Color(0xFF2D6A4F)],
            ),
          ),
          child: Row(children: [
            const Brand(size: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name.isEmpty ? 'السلام عليكم' : 'السلام عليكم يا $name',
                    style: tt.titleLarge?.copyWith(
                        color: cs.onPrimary, fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                Text(longDate(today),
                    style: tt.bodyMedium?.copyWith(color: cs.onPrimary.withOpacity(0.85))),
              ]),
            ),
          ]),
        ),
        _wirdCard(),
        _tasksCard(),
        const MottoCard(),
      ]),
    );
  }
}

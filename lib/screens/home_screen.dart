import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data.dart';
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
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('تقدمك في وردك', style: tt.titleMedium)),
          if (done) Icon(Icons.check_circle, color: cs.primary),
        ]),
        const SizedBox(height: 10),
        if (active)
          Text('ورد اليوم: صفحة ${arNum(pl.from)} إلى ${arNum(pl.to)}',
              style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(value: frac, minHeight: 12),
        ),
        const SizedBox(height: 8),
        Text('قرأت ${arNum(pagesRead)} من ٦٠٤ صفحة (${arNum((frac * 100).round())}٪)'),
        const SizedBox(height: 4),
        Row(children: [
          const Icon(Icons.local_fire_department, size: 20),
          const SizedBox(width: 4),
          Text('${arNum(_streak())} ${_streak() == 1 ? 'يوم' : 'أيام'} متتالية'),
          const Spacer(),
          Text('أيام الإنجاز: ${arNum(daysDone)}'),
        ]),
        if (active) ...[
          const SizedBox(height: 12),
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
            label: Text(done ? 'أنهيت وردك اليوم' : 'اقرأ وردك'),
          ),
        ],
      ]),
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
    return Scaffold(
      appBar: AppBar(title: const Text('الرئيسية')),
      body: PageColumn(children: [
        Text(name.isEmpty ? 'السلام عليكم' : 'السلام عليكم يا $name',
            style: tt.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
        Text(longDate(today)),
        _wirdCard(),
        _tasksCard(),
        const MottoCard(),
      ]),
    );
  }
}

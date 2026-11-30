import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data.dart';
import '../notifier.dart';
import '../recitation.dart';
import '../responsive.dart';
import '../widgets.dart';
import 'reader_screen.dart';

/// ملف شخصي محلي على الجهاز (بدون تسجيل دخول). تسجيل الدخول بالإيميل أو الجوال يُضاف لاحقاً.
class AccountScreen extends StatefulWidget {
  final SharedPreferences prefs;
  const AccountScreen({super.key, required this.prefs});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  late final nameC = TextEditingController(text: widget.prefs.getString('name') ?? '');
  late double font = widget.prefs.getDouble('qfont') ?? 26;
  SharedPreferences get p => widget.prefs;

  // الورد الشخصي: عدد الصفحات يوميا (null = غير مفعل)
  int? get ppd => p.getInt('pw_ppd');
  String get todayKey => dateKey(DateTime.now());
  List<String> get doneDays => p.getStringList('pw_done') ?? [];
  bool get doneToday => doneDays.contains(todayKey);

  Future<void> _setPpd(int? v) async {
    if (v == null) {
      await p.remove('pw_ppd');
    } else {
      await p.setInt('pw_ppd', v);
      if (p.getString('pw_start') == null) await p.setString('pw_start', todayKey);
    }
    setState(() {});
  }

  Future<void> _markPersonalDone() async {
    final l = [...doneDays];
    if (!l.contains(todayKey)) l.add(todayKey);
    await p.setStringList('pw_done', l);
    if (mounted) setState(() {});
  }

  Future<void> _toggleNotif(String key, bool v, {bool def = false}) async {
    await p.setBool(key, v);
    if (v) await Notifier.askPermission();
    await Notifier.apply(p);
    if (mounted) setState(() {});
  }

  Future<void> _pickTime(String hKey, String mKey, int dh) async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: p.getInt(hKey) ?? dh, minute: p.getInt(mKey) ?? 0),
    );
    if (t == null) return;
    await p.setInt(hKey, t.hour);
    await p.setInt(mKey, t.minute);
    await Notifier.apply(p);
    if (mounted) setState(() {});
  }

  Widget _timeRow(String title, String onKey, String hKey, String mKey, int dh) {
    final on = p.getBool(onKey) ?? false;
    final h = p.getInt(hKey) ?? dh, m = p.getInt(mKey) ?? 0;
    return Column(children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(title),
        value: on,
        onChanged: (v) => _toggleNotif(onKey, v),
      ),
      if (on)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            onPressed: () => _pickTime(hKey, mKey, dh),
            icon: const Icon(Icons.schedule),
            label: Text('الوقت: ${fmtTime(context, h, m)}'),
          ),
        ),
    ]);
  }

  Widget _personalWird() {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final v = ppd;
    Widget body;
    if (v == null) {
      body = const Text('اختر كم صفحة تقرأ كل يوم، ويحسب لك التطبيق ورد اليوم.');
    } else {
      final pl = planFor(
          {'startDate': p.getString('pw_start') ?? todayKey, 'pagesPerDay': v, 'totalPages': 604},
          todayKey);
      if (pl == null || pl.state == PlanState.finished) {
        body = const Text('أكملت ختمتك الشخصية. تقبل الله منك. ابدأ من جديد بإعادة اختيار العدد.');
      } else {
        body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('ورد اليوم: صفحة ${arNum(pl.from)} إلى ${arNum(pl.to)}',
              style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold, fontSize: 16)),
          Text('اليوم ${arNum(pl.idx + 1)} من ${arNum(pl.days)}'),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ReaderScreen(
                from: pl.from,
                to: pl.to,
                alreadyDone: doneToday,
                onMarkDone: _markPersonalDone,
                prefs: p,
              ),
            )),
            icon: Icon(doneToday ? Icons.check_circle : Icons.menu_book),
            label: Text(doneToday ? 'أنهيت وردك اليوم' : 'اقرأ وردك'),
          ),
        ]);
      }
    }
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('وردي الشخصي', style: tt.titleMedium),
        const SizedBox(height: 10),
        body,
        const SizedBox(height: 10),
        Row(children: [
          const Text('الصفحات في اليوم: '),
          DropdownButton<int>(
            value: v != null && [1, 2, 3, 4, 5, 6, 8, 10, 15, 20].contains(v) ? v : null,
            hint: Text(v == null ? 'اختر' : arNum(v)),
            items: [for (final n in [1, 2, 3, 4, 5, 6, 8, 10, 15, 20]) DropdownMenuItem(value: n, child: Text(arNum(n)))],
            onChanged: (n) async {
              await p.setString('pw_start', todayKey);
              await _setPpd(n);
            },
          ),
          const Spacer(),
          if (v != null) TextButton(onPressed: () => _setPpd(null), child: const Text('إيقاف')),
        ]),
      ]),
    );
  }

  Widget _reminders() {
    final tt = Theme.of(context).textTheme;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('التذكيرات', style: tt.titleMedium),
        const SizedBox(height: 4),
        _timeRow('تذكير بالورد اليومي', NKey.wirdOn, NKey.wirdH, NKey.wirdM, 20),
        _timeRow('تذكير بسورة الملك', NKey.mulkOn, NKey.mulkH, NKey.mulkM, 21),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('أذكار الصباح (٧ صباحاً)'),
          value: p.getBool(NKey.amOn) ?? true,
          onChanged: (v) => _toggleNotif(NKey.amOn, v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('أذكار المساء (٧ مساءً)'),
          value: p.getBool(NKey.pmOn) ?? true,
          onChanged: (v) => _toggleNotif(NKey.pmOn, v),
        ),
        Text('قد يتأخر التنبيه دقائق حسب توفير البطارية في جوالك.',
            style: Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }

  @override
  void dispose() {
    nameC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final last = widget.prefs.getInt('lastpage');
    final name = nameC.text.trim();
    return Scaffold(
      appBar: isWide(context) ? null : AppBar(title: const Text('حسابي')),
      body: PageColumn(twoColumn: true, children: [
        Center(
          child: CircleAvatar(
            radius: 36,
            backgroundColor: cs.primary,
            foregroundColor: cs.onPrimary,
            child: Text(name.isEmpty ? '؟' : name.characters.first,
                style: const TextStyle(fontSize: 30)),
          ),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('اسمك', style: tt.titleMedium),
            const SizedBox(height: 12),
            TextField(
              controller: nameC,
              maxLength: 24,
              onChanged: (v) {
                widget.prefs.setString('name', clip(v.trim(), 24));
                setState(() {});
              },
              decoration: const InputDecoration(
                hintText: 'يظهر لأصحابك في القروب',
                counterText: '',
              ),
            ),
          ]),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('حجم خط القرآن', style: tt.titleMedium),
            Slider(
              min: 18,
              max: 40,
              divisions: 11,
              value: font,
              label: arNum(font.round()),
              onChanged: (v) {
                setState(() => font = v);
                widget.prefs.setDouble('qfont', v);
              },
            ),
            Center(
              child: Text('بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
                  style: TextStyle(fontSize: font, fontFamily: 'serif')),
            ),
          ]),
        ),
        _personalWird(),
        _reminders(),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('القارئ', style: tt.titleMedium),
            const SizedBox(height: 4),
            Text('اضغط على أي آية في صفحة القراءة لسماعها.',
                style: TextStyle(color: cs.onSurfaceVariant)),
            const SizedBox(height: 8),
            for (final r in reciters)
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                title: Text(r.name),
                value: r.id,
                groupValue: p.getString('qreciter') ?? 'jaber',
                onChanged: (v) {
                  if (v != null) p.setString('qreciter', v);
                  setState(() {});
                },
              ),
          ]),
        ),
        if (last != null)
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('آخر قراءة', style: tt.titleMedium),
              const SizedBox(height: 8),
              Text('صفحة ${arNum(last)}'),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ReaderScreen(initialPage: last, prefs: widget.prefs),
                )),
                child: const Text('أكمل القراءة'),
              ),
            ]),
          ),
        const MottoCard(),
      ]),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data.dart';
import '../widgets.dart';

class LandingScreen extends StatefulWidget {
  final SharedPreferences prefs;
  final void Function(String code) onOpen;
  const LandingScreen({super.key, required this.prefs, required this.onOpen});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  final nameC = TextEditingController();
  final ppdC = TextEditingController(text: '4');
  final meC = TextEditingController();
  final codeC = TextEditingController();
  DateTime start = DateTime.now();
  bool busy = false;

  @override
  void initState() {
    super.initState();
    meC.text = widget.prefs.getString('name') ?? '';
  }

  @override
  void dispose() {
    nameC.dispose();
    ppdC.dispose();
    meC.dispose();
    codeC.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: start,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 2)),
    );
    if (d != null) setState(() => start = d);
  }

  Future<void> _create() async {
    final v = int.tryParse(ppdC.text.trim());
    final me = clip(meC.text.trim(), 24);
    if (me.isEmpty) {
      _snack('اكتب اسمك');
      return;
    }
    if (v == null || v < 1 || v > 604) {
      _snack('اكتب عدد صفحات صحيح بين ١ و ٦٠٤');
      return;
    }
    setState(() => busy = true);
    final sb = Supabase.instance.client;
    final uid = sb.auth.currentUser!.id;
    final code = newCode();
    final groupName = clip(nameC.text.trim(), 40);
    try {
      await sb.from('groups').insert({
        'code': code,
        'name': groupName.isEmpty ? 'ختمة القروب' : groupName,
        'pages_per_day': v,
        'start_date': dateKey(start),
        'total_pages': 604,
      });
      await sb.from('members').insert({
        'group_code': code,
        'user_id': uid,
        'name': me,
      });
      await widget.prefs.setString('name', me);
      widget.onOpen(code);
    } catch (e) {
      if (mounted) setState(() => busy = false);
      _snack('ما انشأ القروب. تأكد إنك شغّلت schema.sql في Supabase.');
    }
  }

  void _join() {
    final code = parseCode(codeC.text);
    if (code == null) {
      _snack('الرمز غير صحيح');
      return;
    }
    widget.onOpen(code);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final sub = tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant);
    final days = () {
      final v = int.tryParse(ppdC.text.trim());
      if (v == null || v < 1 || v > 604) return '';
      return 'تخلص الختمة في ${arNum((604 / v).ceil())} يوم (المصحف ٦٠٤ صفحة)';
    }();

    return Scaffold(
      body: PageColumn(children: [
        const SizedBox(height: 8),
        Column(children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: cs.primary,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(Icons.menu_book, color: cs.onPrimary, size: 36),
          ),
          const SizedBox(height: 12),
          Text('الرفيق الصالح',
              style: tt.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text('ختمة جماعية مع أصحابك', style: sub),
        ]),
        const MottoCard(),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('ابدأ ختمة جديدة', style: tt.titleMedium),
              const SizedBox(height: 14),
              TextField(
                controller: nameC,
                maxLength: 40,
                decoration: const InputDecoration(
                  labelText: 'اسم القروب',
                  hintText: 'مثلاً: ختمة الشباب',
                  border: OutlineInputBorder(),
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ppdC,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'الصفحات في اليوم',
                  border: OutlineInputBorder(),
                ),
              ),
              if (days.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(days, style: sub),
                ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.event),
                label: Text('تاريخ البداية: ${longDate(dateKey(start))}'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: meC,
                maxLength: 24,
                decoration: const InputDecoration(
                  labelText: 'اسمك في القروب',
                  border: OutlineInputBorder(),
                  counterText: '',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: busy ? null : _create,
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                child: const Text('ابدأ الختمة'),
              ),
            ],
          ),
        ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('عندك رمز أو رابط قروب؟', style: tt.titleMedium),
              const SizedBox(height: 14),
              TextField(
                controller: codeC,
                textDirection: TextDirection.ltr,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'الصق الرابط أو الرمز',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _join,
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                child: const Text('افتح القروب'),
              ),
            ],
          ),
        ),
      ]),
    );
  }
}

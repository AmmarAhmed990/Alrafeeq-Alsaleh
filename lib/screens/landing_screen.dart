import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../appearance.dart';
import '../data.dart';
import '../responsive.dart';
import '../widgets.dart';
import '../i18n.dart';
import 'sign_in_screen.dart';

class LandingScreen extends StatefulWidget {
  final SharedPreferences prefs;
  final void Function(String code) onOpen;
  final bool pushed; // مفتوحة فوق مجموعة موجودة (مجموعة إضافية)
  const LandingScreen({super.key, required this.prefs, required this.onOpen, this.pushed = false});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  final nameC = TextEditingController();
  final ppdC = TextEditingController(text: '4');
  final meC = TextEditingController();
  final codeC = TextEditingController();
  DateTime start = DateTime.now();
  bool isPublic = false;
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
      firstDate: now.subtract(Duration(days: 365)),
      lastDate: now.add(Duration(days: 365 * 2)),
    );
    if (d != null) setState(() => start = d);
  }

  Future<void> _create() async {
    if (!await requireSignIn(context, reason: tr('سجّل دخولك لتنشئ ختمة جماعية.'))) return;
    if (!mounted) return;
    final v = int.tryParse(ppdC.text.trim());
    final me = clip(meC.text.trim(), 24);
    if (me.isEmpty) {
      _snack(tr('اكتب اسمك'));
      return;
    }
    if (v == null || v < 1 || v > 604) {
      _snack(tr('اكتب عدد صفحات صحيح بين ١ و ٦٠٤'));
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
        'name': groupName.isEmpty ? tr('ختمة القروب') : groupName,
        'pages_per_day': v,
        'start_date': dateKey(start),
        'total_pages': 604,
        'is_public': isPublic,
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
      _snack(tr('ما انشأ القروب. تأكد إنك شغّلت schema.sql في Supabase.'));
    }
  }

  Future<void> _join() async {
    if (!await requireSignIn(context, reason: tr('سجّل دخولك لتنضم إلى الختمة الجماعية.'))) return;
    if (!mounted) return;
    final code = parseCode(codeC.text);
    if (code == null) {
      _snack(tr('الرمز غير صحيح'));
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
      return trf('تخلص الختمة في {0} يوم (المصحف ٦٠٤ صفحة)', [arNum((604 / v).ceil())]);
    }();

    return Scaffold(
      appBar: widget.pushed ? AppBar(title: Text(tr('مجموعة جديدة أو انضمام'))) : null,
      body: PageColumn(children: [
        Row(children: [
          if (!isWide(context)) ...[LangSwitch(), SizedBox(width: 8), ThemeSwitch()],
          Spacer(),
          KhatmaInfoChip(),
        ]),
        Column(children: [
          Brand(size: 72),
          SizedBox(height: 12),
          Text(tr('الرفيق الصالح'),
              style: tt.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
          SizedBox(height: 2),
          Text(tr('ختمة جماعية مع أصحابك'), style: sub),
        ]),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('ابدأ ختمة جديدة'), style: tt.titleMedium),
              SizedBox(height: 14),
              TextField(
                controller: nameC,
                maxLength: 40,
                decoration: InputDecoration(
                  labelText: tr('اسم القروب'),
                  hintText: tr('مثلاً: ختمة الشباب'),
                  counterText: '',
                ),
              ),
              SizedBox(height: 12),
              TextField(
                controller: ppdC,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: tr('الصفحات في اليوم'),
                ),
              ),
              if (days.isNotEmpty)
                Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(days, style: sub),
                ),
              SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: Icon(Icons.event),
                label: Text(trf('تاريخ البداية: {0}', [longDate(dateKey(start))])),
                style: OutlinedButton.styleFrom(minimumSize: Size.fromHeight(52)),
              ),
              SizedBox(height: 12),
              TextField(
                controller: meC,
                maxLength: 24,
                decoration: InputDecoration(
                  labelText: tr('اسمك في القروب'),
                  counterText: '',
                ),
              ),
              SizedBox(height: 12),
              PrivacyChoice(value: isPublic, onChanged: (v) => setState(() => isPublic = v)),
              SizedBox(height: 16),
              FilledButton(
                onPressed: busy ? null : _create,
                style: FilledButton.styleFrom(minimumSize: Size.fromHeight(52)),
                child: Text(tr('ابدأ الختمة')),
              ),
            ],
          ),
        ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('عندك رمز أو رابط قروب؟'), style: tt.titleMedium),
              SizedBox(height: 14),
              TextField(
                controller: codeC,
                textDirection: TextDirection.ltr,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: tr('الصق الرابط أو الرمز'),
                ),
              ),
              SizedBox(height: 12),
              OutlinedButton(
                onPressed: _join,
                style: OutlinedButton.styleFrom(minimumSize: Size.fromHeight(52)),
                child: Text(tr('افتح القروب')),
              ),
            ],
          ),
        ),
      ]),
    );
  }
}

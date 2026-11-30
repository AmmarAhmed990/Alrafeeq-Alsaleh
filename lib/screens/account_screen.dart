import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../account_sync.dart';
import '../data.dart';
import '../appearance.dart';
import '../notifier.dart';
import '../responsive.dart';
import '../widgets.dart';
import 'reader_screen.dart';

/// حسابي: تسجيل الدخول بـ Google أو رقم الجوال لحفظ التقدم، ثم الإعدادات الشخصية.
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

  @override
  void initState() {
    super.initState();
    accountTick.addListener(_onAccount);
  }

  void _onAccount() {
    if (!mounted) return;
    final n = p.getString('name') ?? '';
    if (nameC.text != n) nameC.text = n;
    setState(() => font = p.getDouble('qfont') ?? 26);
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _google() async {
    try {
      await AccountSync.google();
    } catch (e) {
      _snack('تعذّر بدء تسجيل الدخول بـ Google. تأكد من تفعيله في Supabase.');
    }
  }

  Future<void> _phone() async {
    final phoneC = TextEditingController();
    final codeC = TextEditingController();
    String? phone;
    bool linking = false, busy = false;
    String? err;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          Future<void> send() async {
            final ph = AccountSync.normalizePhone(phoneC.text);
            if (ph.length < 10) {
              set(() => err = 'اكتب رقم جوال صحيح');
              return;
            }
            set(() {
              busy = true;
              err = null;
            });
            try {
              linking = await AccountSync.sendPhoneCode(ph);
              set(() => phone = ph);
            } catch (e) {
              set(() => err = 'تعذّر إرسال الرمز. تأكد من الرقم وحاول مرة أخرى.');
            }
            set(() => busy = false);
          }

          Future<void> verify() async {
            set(() {
              busy = true;
              err = null;
            });
            try {
              await AccountSync.verifyPhoneCode(phone!, codeC.text, linking: linking);
              if (ctx.mounted) Navigator.of(ctx).pop();
              _snack('تم تسجيل الدخول. تقدمك محفوظ الآن.');
            } catch (e) {
              set(() {
                busy = false;
                err = 'الرمز غير صحيح أو انتهت صلاحيته.';
              });
            }
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(phone == null ? 'الدخول برقم الجوال' : 'أدخل رمز التحقق',
                    style: Theme.of(ctx).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(phone == null
                    ? 'نرسل لك رمزاً في رسالة نصية.'
                    : 'أرسلنا الرمز إلى $phone'),
                const SizedBox(height: 16),
                if (phone == null)
                  TextField(
                    controller: phoneC,
                    autofocus: true,
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(hintText: '05XXXXXXXX'),
                    onSubmitted: (_) => send(),
                  )
                else
                  TextField(
                    controller: codeC,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.center,
                    maxLength: 6,
                    decoration: const InputDecoration(hintText: '••••••', counterText: ''),
                    onSubmitted: (_) => verify(),
                  ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: busy ? null : (phone == null ? send : verify),
                  child: Text(busy
                      ? 'لحظة…'
                      : phone == null
                          ? 'أرسل الرمز'
                          : 'تأكيد'),
                ),
              ],
            ),
          );
        },
      ),
    );
    phoneC.dispose();
    codeC.dispose();
  }

  Future<void> _signOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text('تقدمك محفوظ في حسابك، وسيُمسح من هذا الجهاز حتى تسجّل الدخول مرة أخرى.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('تسجيل الخروج')),
        ],
      ),
    );
    if (ok == true) await AccountSync.signOut();
  }

  Future<void> _deleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('حذف حسابي وبياناتي'),
        content: const Text(
            'سيُحذف حسابك نهائياً مع وردك ومهامك وإعداداتك، وعضويتك وإنجازك في المجموعات، والمجموعات التي أنشأتها. لا يمكن التراجع عن هذا.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(c).colorScheme.error),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('حذف نهائي'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await AccountSync.deleteAccount();
      _snack('تم حذف حسابك وبياناتك.');
    } catch (_) {
      _snack('تعذّر حذف الحساب. تأكد من الاتصال وحاول مرة أخرى.');
    }
  }

  Widget _legal() {
    final cs = Theme.of(context).colorScheme;
    void open(String page) => launchUrl(
          Uri.parse('https://ammarahmed990.github.io/Alrafeeq-Alsaleh/$page'),
          mode: LaunchMode.externalApplication,
        );
    return Column(children: [
      Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
        TextButton(onPressed: () => open('privacy.html'), child: const Text('سياسة الخصوصية')),
        TextButton(onPressed: () => open('terms.html'), child: const Text('شروط الاستخدام')),
      ]),
      TextButton(
        onPressed: _deleteAccount,
        style: TextButton.styleFrom(foregroundColor: cs.error),
        child: const Text('حذف حسابي وبياناتي'),
      ),
    ]);
  }

  Widget _authCard() {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return ValueListenableBuilder<int>(
      valueListenable: accountTick,
      builder: (_, __, ___) {
        if (AccountSync.signedIn) {
          return Panel(
            child: Row(children: [
              CircleAvatar(
                backgroundColor: cs.primaryContainer,
                child: Icon(Icons.verified_user, color: cs.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('تقدمك محفوظ في حسابك', style: tt.titleMedium),
                  const SizedBox(height: 2),
                  Text(AccountSync.identityLabel,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(color: cs.onSurfaceVariant)),
                ]),
              ),
              TextButton(onPressed: _signOut, child: const Text('خروج')),
            ]),
          );
        }
        return Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('احفظ تقدمك', style: tt.titleMedium),
            const SizedBox(height: 4),
            Text('سجّل دخولك ليُحفظ وردك ومهامك وإعداداتك، وتستعيدها على أي جهاز.',
                style: TextStyle(color: cs.onSurfaceVariant)),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _google,
              icon: const Icon(Icons.account_circle_outlined),
              label: const Text('المتابعة بحساب Google'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              onPressed: _phone,
              icon: const Icon(Icons.phone_iphone),
              label: const Text('المتابعة برقم الجوال'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
            ValueListenableBuilder<String?>(
              valueListenable: AccountSync.authError,
              builder: (_, e, __) => e == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text('لم يكتمل تسجيل الدخول. حاول مرة أخرى.',
                          style: TextStyle(color: cs.error)),
                    ),
            ),
          ]),
        );
      },
    );
  }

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
    accountTick.removeListener(_onAccount);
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
      appBar: isWide(context) ? null : AppBar(
              title: const Text('حسابي'),
              actions: const [ThemeSwitch(), SizedBox(width: 12)],
            ),
      body: PageColumn(twoColumn: true, span: 1, children: [
        _authCard(),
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
        _legal(),
      ]),
    );
  }
}

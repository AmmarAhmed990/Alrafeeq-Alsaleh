import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../account_sync.dart';
import '../config.dart';
import '../contact.dart';
import '../data.dart';
import '../appearance.dart';
import '../notifier.dart';
import '../prayer.dart';
import '../responsive.dart';
import '../widgets.dart';
import '../web_push_card.dart';
import 'reader_screen.dart';
import 'onboarding_screen.dart';
import '../i18n.dart';

/// حسابي: تسجيل الدخول بـ Google لحفظ التقدم، ثم الإعدادات الشخصية.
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
      _snack(tr('تعذّر بدء تسجيل الدخول بـ Google. تأكد من تفعيله في Supabase.'));
    }
  }

  Future<void> _apple() async {
    try {
      await AccountSync.apple();
    } catch (e) {
      _snack(tr('تعذّر بدء تسجيل الدخول بحساب Apple.'));
    }
  }

  /// زر Apple يظهر في iOS فقط (شرط App Store).
  bool get _showApple => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  Future<void> _signOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('تسجيل الخروج')),
        content: Text(tr('تقدمك محفوظ في حسابك، وسيُمسح من هذا الجهاز حتى تسجّل الدخول مرة أخرى.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('تسجيل الخروج'))),
        ],
      ),
    );
    if (ok == true) await AccountSync.signOut();
  }

  Future<void> _deleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('حذف حسابي وبياناتي')),
        content: Text(
            tr('سيُحذف حسابك نهائياً مع وردك ومهامك وإعداداتك، وعضويتك وإنجازك في المجموعات، والمجموعات التي أنشأتها. لا يمكن التراجع عن هذا.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('إلغاء'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(c).colorScheme.error),
            onPressed: () => Navigator.pop(c, true),
            child: Text(tr('حذف نهائي')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await AccountSync.deleteAccount();
      _snack(tr('تم حذف حسابك وبياناتك.'));
    } catch (_) {
      _snack(tr('تعذّر حذف الحساب. تأكد من الاتصال وحاول مرة أخرى.'));
    }
  }

  Widget _sourcesCard() {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    Widget item(IconData icon, String title, String sub, {String? url}) => InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: url == null
              ? null
              : () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 20, color: cs.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(sub, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                ]),
              ),
              if (url != null) Icon(Icons.open_in_new, size: 16, color: cs.onSurfaceVariant),
            ]),
          ),
        );
    // مطوية: تظهر المصادر عند الضغط فقط
    return Panel(
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 4),
          leading: Icon(Icons.info_outline, color: cs.primary),
          title: Text(tr('المصادر والمراجع'), style: tt.titleMedium),
          children: [
        item(Icons.menu_book_outlined, tr('نص القرآن الكريم'), tr('alquran.cloud · الرسم العثماني'),
            url: 'https://alquran.cloud'),
        item(Icons.graphic_eq, tr('التلاوة'), tr('الشيخ علي جابر · quran.com'), url: 'https://quran.com'),
        item(Icons.lightbulb_outline, tr('التفسير'),
            tr('التفسير الميسر · نخبة من العلماء · مجمع الملك فهد لطباعة المصحف الشريف'),
            url: 'https://quran.com'),
        item(Icons.auto_stories_outlined, tr('الأذكار والأدعية'),
            tr('حصن المسلم للشيخ سعيد بن علي القحطاني')),
        item(Icons.library_books_outlined, tr('كتب الحديث'),
            tr('صحيح البخاري، صحيح مسلم، سنن أبي داود، سنن الترمذي، سنن النسائي، سنن ابن ماجه، المستدرك للحاكم')),
          ],
        ),
      ),
    );
  }

  /// «عن التطبيق»: فكرة التطبيق ومزاياه، مطوية مثل المصادر.
  Widget _aboutCard() {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    Widget point(IconData icon, String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 20, color: cs.primary),
            const SizedBox(width: 12),
            Expanded(child: Text(text)),
          ]),
        );
    return Panel(
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 4),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          leading: Icon(Icons.auto_awesome_outlined, color: cs.primary),
          title: Text(tr('عن التطبيق'), style: tt.titleMedium),
          children: [
            Text(
              tr('«الرفيق الصالح» هو مساحة رقمية هادئة وموثوقة، صُممت لتكون رفيقك اليومي في رحلتك الإيمانية، وتجمع لك كل ما تحتاجه لتنظيم عباداتك وأورادك اليومية في مكان واحد، بكل يسر وسكينة.'),
              style: tt.bodyLarge,
            ),
            const SizedBox(height: 10),
            point(Icons.groups_outlined, tr('ختمة جماعية: أنشئ مجموعة، وحدد صفحات اليوم، وادعُ أصحابك، وشجّعوا بعضكم حتى تكتمل الختمة.')),
            point(Icons.menu_book_outlined, tr('قراءة المصحف مع تلاوة الشيخ علي جابر، ووضع تركيز يكتم الإشعارات أثناء القراءة.')),
            point(Icons.task_alt, tr('ورد شخصي ومهام يومية مع حلقة تقدم تشجعك على الإنجاز.')),
            point(Icons.wb_sunny_outlined, tr('أذكار الصباح والمساء والنوم والسفر والأدعية النبوية، مع مصادرها وعدّاد للتسبيح.')),
            point(Icons.notifications_active_outlined, tr('تذكيرات بالورد وسورة الملك والأذكار والوتر والحوقلة، وبمواسم الطاعات.')),
            point(Icons.chat_bubble_outline, tr('«رفيق»: مساعد يرتب مهامك، ويعدّل تذكيراتك، ويحسب زكاتك، ويذكّرك بالسنن.')),
          ],
        ),
      ),
    );
  }

  Widget _contactCard() {
    final cs = Theme.of(context).colorScheme;
    return LiftTile(
      onTap: () => openContactEmail(subject: tr('تطبيق الرفيق الصالح')),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(12)),
          child: Icon(Icons.mail_outline, color: cs.primary),
        ),
        SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('تواصل معنا'), style: Theme.of(context).textTheme.titleMedium),
            SizedBox(height: 2),
            Text(contactEmail,
                textDirection: TextDirection.ltr,
                style: TextStyle(color: cs.onSurfaceVariant)),
          ]),
        ),
        Icon(Icons.open_in_new, size: 18, color: cs.onSurfaceVariant),
      ]),
    );
  }

  Widget _legal() {
    final cs = Theme.of(context).colorScheme;
    void open(String page) => launchUrl(
          Uri.parse('$webUrl/$page'),
          mode: LaunchMode.externalApplication,
        );
    return Column(children: [
      Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
        TextButton(onPressed: () => open('privacy.html'), child: Text(tr('سياسة الخصوصية'))),
        TextButton(onPressed: () => open('terms.html'), child: Text(tr('شروط الاستخدام'))),
      ]),
      TextButton(
        onPressed: _deleteAccount,
        style: TextButton.styleFrom(foregroundColor: cs.error),
        child: Text(tr('حذف حسابي وبياناتي')),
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
              SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('تقدمك محفوظ في حسابك'), style: tt.titleMedium),
                  SizedBox(height: 2),
                  Text(AccountSync.identityLabel,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(color: cs.onSurfaceVariant)),
                ]),
              ),
              TextButton(onPressed: _signOut, child: Text(tr('خروج'))),
            ]),
          );
        }
        return Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('احفظ تقدمك'), style: tt.titleMedium),
            SizedBox(height: 4),
            Text(tr('سجّل دخولك ليُحفظ وردك ومهامك وإعداداتك، وتستعيدها على أي جهاز.'),
                style: TextStyle(color: cs.onSurfaceVariant)),
            SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _google,
              icon: Icon(Icons.account_circle_outlined),
              label: Text(tr('المتابعة بحساب Google')),
              style: OutlinedButton.styleFrom(minimumSize: Size.fromHeight(52)),
            ),
            if (_showApple) ...[
              SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _apple,
                icon: Icon(Icons.apple),
                label: Text(tr('المتابعة بحساب Apple')),
                style: FilledButton.styleFrom(
                  minimumSize: Size.fromHeight(52),
                  backgroundColor: Colors.black,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
            ValueListenableBuilder<String?>(
              valueListenable: AccountSync.authError,
              builder: (_, e, __) => e == null
                  ? SizedBox.shrink()
                  : Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text(tr('لم يكتمل تسجيل الدخول. حاول مرة أخرى.'),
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

  Widget _timeRow(String title, String onKey, String hKey, String mKey, int dh, {bool defOn = false}) {
    final on = p.getBool(onKey) ?? defOn;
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
            icon: Icon(Icons.schedule),
            label: Text(trf('الوقت: {0}', [fmtTime(context, h, m)])),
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
      body = Text(tr('اختر كم صفحة تقرأ كل يوم، ويحسب لك التطبيق ورد اليوم.'));
    } else {
      final pl = planFor(
          {'startDate': p.getString('pw_start') ?? todayKey, 'pagesPerDay': v, 'totalPages': 604},
          todayKey);
      if (pl == null || pl.state == PlanState.finished) {
        body = Text(tr('أكملت ختمتك الشخصية. تقبل الله منك. ابدأ من جديد بإعادة اختيار العدد.'));
      } else {
        body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(trf('ورد اليوم: صفحة {0} إلى {1}', [arNum(pl.from), arNum(pl.to)]),
              style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold, fontSize: 16)),
          Text(trf('اليوم {0} من {1}', [arNum(pl.idx + 1), arNum(pl.days)])),
          SizedBox(height: 10),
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
            label: Text(doneToday ? tr('أنهيت وردك اليوم') : tr('اقرأ وردك')),
          ),
        ]);
      }
    }
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('وردي الشخصي'), style: tt.titleMedium),
        SizedBox(height: 10),
        body,
        SizedBox(height: 10),
        Row(children: [
          Text(tr('الصفحات في اليوم: ')),
          DropdownButton<int>(
            value: v != null && [1, 2, 3, 4, 5, 6, 8, 10, 15, 20].contains(v) ? v : null,
            hint: Text(v == null ? tr('اختر') : arNum(v)),
            items: [for (final n in [1, 2, 3, 4, 5, 6, 8, 10, 15, 20]) DropdownMenuItem(value: n, child: Text(arNum(n)))],
            onChanged: (n) async {
              await p.setString('pw_start', todayKey);
              await _setPpd(n);
            },
          ),
          Spacer(),
          if (v != null) TextButton(onPressed: () => _setPpd(null), child: Text(tr('إيقاف'))),
        ]),
      ]),
    );
  }

  /// منبه الحوقلة: تشغيل/إيقاف، واختيار التكرار.
  Widget _hawqala() {
    final on = p.getBool(NKey.hqOn) ?? false;
    final every = p.getInt(NKey.hqEvery) ?? 3;
    String label(int h) => switch (h) {
          1 => tr('كل ساعة'),
          24 => tr('كل ٢٤ ساعة'),
          _ => trf('كل {0} ساعات', [arNum(h)]),
        };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(tr('منبه الحوقلة')),
        subtitle: Text(tr('تذكير بقول: لا حول ولا قوة إلا بالله')),
        value: on,
        onChanged: (v) => _toggleNotif(NKey.hqOn, v),
      ),
      if (on) ...[
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final h in hawqalaIntervals)
            ChoiceChip(
              label: Text(label(h)),
              selected: every == h,
              onSelected: (_) async {
                await p.setInt(NKey.hqEvery, h);
                await Notifier.apply(p);
                if (mounted) setState(() {});
              },
            ),
        ]),
        SizedBox(height: 6),
        Text(tr('لا يصل التذكير في ساعات النوم (من ١٢ ليلاً إلى ٧ صباحاً).'),
            style: Theme.of(context).textTheme.bodySmall),
        SizedBox(height: 8),
      ],
    ]);
  }

  bool remindersOpen = false;

  /// عدد التذكيرات المفعّلة (بنفس القيم الافتراضية المستخدمة في القائمة).
  int get _activeReminders => [
        p.getBool(NKey.wirdOn) ?? false,
        p.getBool(NKey.mulkOn) ?? false,
        p.getBool(NKey.amOn) ?? true,
        p.getBool(NKey.pmOn) ?? true,
        p.getBool(NKey.witrOn) ?? false,
        hasLocation(p) && (p.getBool(NKey.ptOn) ?? true),
        hasLocation(p) && (p.getBool(NKey.aduaOn) ?? true),
        p.getBool(NKey.hqOn) ?? false,
        p.getBool(NKey.sunnahOn) ?? true,
      ].where((b) => b).length;

  /// التذكيرات: خانة واحدة فيها ملخّص، وتُفتح القائمة كاملة عند الضغط.
  Widget _reminders() {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final n = _activeReminders;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => remindersOpen = !remindersOpen),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Icon(Icons.notifications_active_outlined, color: cs.primary),
              SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('التذكيرات'), style: tt.titleMedium),
                  Text(switch (n) {
                    0 => tr('لا توجد تذكيرات مفعّلة'),
                    1 => tr('تذكير واحد مفعّل'),
                    2 => tr('تذكيران مفعّلان'),
                    <= 10 => trf('{0} تذكيرات مفعّلة', [arNum(n)]),
                    _ => trf('{0} تذكيراً مفعّلاً', [arNum(n)]),
                  },
                      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                ]),
              ),
              Icon(remindersOpen ? Icons.expand_less : Icons.expand_more),
            ]),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          alignment: Alignment.topCenter,
          child: !remindersOpen ? const SizedBox(width: double.infinity) : _reminderList(),
        ),
      ]),
    );
  }

  Widget _reminderList() {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(height: 4),
        if (kIsWeb) WebPushCard(prefs: p),
        _timeRow(tr('تذكير بالورد اليومي'), NKey.wirdOn, NKey.wirdH, NKey.wirdM, 20),
        _timeRow(tr('تذكير بسورة الملك'), NKey.mulkOn, NKey.mulkH, NKey.mulkM, 21),
        _timeRow(tr('أذكار الصباح'), NKey.amOn, NKey.amH, NKey.amM, 7, defOn: true),
        _timeRow(tr('أذكار المساء'), NKey.pmOn, NKey.pmH, NKey.pmM, 19, defOn: true),
        _timeRow(tr('تذكير بصلاة الوتر'), NKey.witrOn, NKey.witrH, NKey.witrM, 22),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('تذكير قبل الأذان بعشر دقائق')),
          subtitle: Text(hasLocation(p)
              ? trf('المدينة: {0}', [tr(p.getString(PKey.city) ?? 'موقعي الحالي')])
              : tr('حدد مدينتك من بطاقة مواقيت الصلاة في الرئيسية')),
          value: p.getBool(NKey.ptOn) ?? true,
          onChanged: (v) => _toggleNotif(NKey.ptOn, v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('تذكير بالدعاء بين الأذان والإقامة')),
          value: p.getBool(NKey.aduaOn) ?? true,
          onChanged: (v) => _toggleNotif(NKey.aduaOn, v),
        ),
        if (hasLocation(p))
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () async {
                if (await pickPrayerLocation(context, p) && mounted) setState(() {});
              },
              icon: Icon(Icons.location_on_outlined),
              label: Text(tr('تغيير المدينة')),
            ),
          ),
        _hawqala(),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('تنبيهات السنن والمواسم')),
          subtitle: Text(tr('صيام الاثنين والخميس، الأيام البيض، عشر ذي الحجة')),
          value: p.getBool(NKey.sunnahOn) ?? true,
          onChanged: (v) => _toggleNotif(NKey.sunnahOn, v),
        ),
        Text(tr('قد يتأخر التنبيه دقائق حسب توفير البطارية في جوالك.'),
            style: Theme.of(context).textTheme.bodySmall),
    ]);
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
    return Scaffold(
      appBar: isWide(context) ? null : AppBar(
              title: Text(tr('حسابي')),
              actions: [LangSwitch(), SizedBox(width: 8), ThemeSwitch(), SizedBox(width: 12)],
            ),
      body: PageColumn(twoColumn: true, span: 1, children: [
        _authCard(),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('حجم خط القرآن'), style: tt.titleMedium),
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
                  style: GoogleFonts.amiriQuran(fontSize: font, height: 1.9)),
            ),
          ]),
        ),
        _personalWird(),
        _reminders(),
        if (last != null)
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(tr('آخر قراءة'), style: tt.titleMedium),
              SizedBox(height: 8),
              Text(trf('صفحة {0}', [arNum(last)])),
              SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ReaderScreen(initialPage: last, prefs: widget.prefs),
                )),
                child: Text(tr('أكمل القراءة')),
              ),
            ]),
          ),
        _aboutCard(),
        LiftTile(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (c) => OnboardingScreen(onDone: () => Navigator.of(c).pop()),
          )),
          child: Row(children: [
            Icon(Icons.play_circle_outline, color: Theme.of(context).colorScheme.primary),
            SizedBox(width: 12),
            Expanded(child: Text(tr('عرض الجولة التعريفية'), style: Theme.of(context).textTheme.titleMedium)),
            Icon(Icons.chevron_right),
          ]),
        ),
        _sourcesCard(),
        _contactCard(),
        _legal(),
      ]),
    );
  }
}

import 'dart:async';
import 'dart:io' show exit;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'appearance.dart';
import 'data.dart';
import 'desktop_notifier.dart';
import 'i18n.dart';
import 'prayer_core.dart';
import 'reminders_hook.dart';
import 'theme.dart';
import 'widgets.dart';

/// نسخة الكمبيوتر (ويندوز): مواقيت الصلاة وتنبيهاتها فقط. بلا حساب ولا قراءة ولا Supabase.
/// تُبنى من windows.yml بـ ‎-t lib/main_desktop.dart.
Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (args.contains('--clear')) {
    try {
      await DesktopNotifier.clear();
    } catch (_) {}
    exit(0);
  }
  await loadThemeMode();
  await loadLang();
  final p = await SharedPreferences.getInstance();
  rescheduleReminders = DesktopNotifier.apply;
  runApp(DesktopApp(prefs: p));
}

class DesktopApp extends StatelessWidget {
  final SharedPreferences prefs;
  const DesktopApp({super.key, required this.prefs});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([appLang, appThemeMode]),
      builder: (_, __) => MaterialApp(
        title: tr('الرفيق الصالح'),
        debugShowCheckedModeBanner: false,
        locale: Locale(appLang.value),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: appTheme(Brightness.light),
        darkTheme: appTheme(Brightness.dark),
        themeMode: appThemeMode.value,
        home: DesktopPrayerScreen(key: ValueKey(appLang.value), prefs: prefs),
      ),
    );
  }
}

class DesktopPrayerScreen extends StatefulWidget {
  final SharedPreferences prefs;
  const DesktopPrayerScreen({super.key, required this.prefs});

  @override
  State<DesktopPrayerScreen> createState() => _DesktopPrayerScreenState();
}

class _DesktopPrayerScreenState extends State<DesktopPrayerScreen> {
  SharedPreferences get p => widget.prefs;
  Timer? tick;
  String day = dateKey(DateTime.now());
  bool failed = false; // تعذّر تشغيل التنبيهات في هذا الجهاز

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _apply());
    tick = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted) return;
      final now = dateKey(DateTime.now());
      if (now != day) {
        day = now;
        _apply(); // يوم جديد والتطبيق مفتوح
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    tick?.cancel();
    super.dispose();
  }

  Future<void> _apply() async {
    final ok = await DesktopNotifier.apply(p);
    if (mounted && failed == ok) setState(() => failed = !ok);
  }

  Future<void> _pickCity() async {
    if (await pickPrayerLocation(context, p) && mounted) setState(() {});
  }

  String _hm(DateTime t) => arText(TimeOfDay.fromDateTime(t).format(context));

  Widget _switch(String key, String label) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(label, style: const TextStyle(fontSize: 15)),
        value: p.getBool(key) ?? true,
        onChanged: (v) async {
          await p.setBool(key, v);
          if (mounted) setState(() {});
          await _apply();
        },
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final now = DateTime.now();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(padding: const EdgeInsets.all(20), children: [
              Row(children: [
                const Brand(size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('مواقيت الصلاة'), style: tt.titleMedium),
                    Text(todayLabel(now), style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                  ]),
                ),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      onPressed: _pickCity,
                      icon: const Icon(Icons.location_on_outlined, size: 18),
                      label: Text(hasLocation(p) ? tr(p.getString(PKey.city) ?? 'موقعي الحالي') : tr('حدد مدينتك'),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const LangSwitch(),
                const SizedBox(width: 8),
                const ThemeSwitch(),
              ]),
              const SizedBox(height: 16),
              if (!hasLocation(p)) _empty(cs, tt) else ..._times(cs, now),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _empty(ColorScheme cs, TextTheme tt) => Panel(
        child: Column(children: [
          Icon(Icons.mosque_outlined, size: 48, color: cs.primary),
          const SizedBox(height: 12),
          Text(tr('حدد مدينتك لعرض مواقيت الصلاة وتنبيهاتها.'), textAlign: TextAlign.center, style: tt.bodyLarge),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _pickCity,
            icon: const Icon(Icons.location_on_outlined),
            label: Text(tr('حدد مدينتك')),
          ),
        ]),
      );

  List<Widget> _times(ColorScheme cs, DateTime now) {
    final today = prayerTimesFor(p, now)!;
    final times = fivePrayers(today);
    var next = times.indexWhere((t) => t.isAfter(now));
    final nextTime =
        next >= 0 ? times[next] : prayerTimesFor(p, DateTime(now.year, now.month, now.day + 1))!.fajr;
    if (next < 0) next = 0;
    final left = nextTime.difference(now);
    final h = left.inHours, m = left.inMinutes % 60;
    final leftText = h > 0 ? trf('بعد {0} س و{1} د', [arNum(h), arNum(m)]) : trf('بعد {0} دقيقة', [arNum(m + 1)]);

    Widget row(String name, DateTime t, {bool selected = false, bool quiet = false}) {
      final color = selected ? cs.primary : (quiet ? cs.onSurfaceVariant : cs.onSurface);
      final style = TextStyle(
          fontSize: quiet ? 14 : 17, color: color, fontWeight: selected ? FontWeight.w700 : FontWeight.w500);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          Expanded(child: Text(name, style: style)),
          Text(_hm(t), style: style),
        ]),
      );
    }

    return [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('الصلاة القادمة'), style: TextStyle(color: cs.onPrimaryContainer, fontSize: 13)),
              Text(tr(prayerNames[next]),
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: cs.onPrimaryContainer)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(_hm(nextTime),
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: cs.onPrimaryContainer)),
            Text(leftText, style: TextStyle(color: cs.onPrimaryContainer, fontSize: 13)),
          ]),
        ]),
      ),
      const SizedBox(height: 14),
      Panel(
        child: Column(children: [
          for (var i = 0; i < 5; i++) ...[
            row(tr(prayerNames[i]), times[i], selected: i == next),
            if (i == 0) row(tr('الشروق'), today.sunrise, quiet: true),
          ],
        ]),
      ),
      const SizedBox(height: 14),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('التنبيهات'), style: Theme.of(context).textTheme.titleSmall),
          _switch(DesktopNotifier.beforeOn, tr('قبل الأذان بعشر دقائق')),
          _switch(DesktopNotifier.atOn, tr('عند دخول وقت الصلاة')),
          const SizedBox(height: 6),
          Text(
            failed
                ? tr('تعذّر تشغيل التنبيهات في هذا الجهاز. المواقيت تعمل كالمعتاد.')
                : tr('تصلك التنبيهات والتطبيق مغلق، ما دام الكمبيوتر يعمل.'),
            style: TextStyle(fontSize: 13, color: failed ? cs.error : cs.onSurfaceVariant),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      Text(tr('حسب تقويم أم القرى'),
          textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
    ];
  }
}

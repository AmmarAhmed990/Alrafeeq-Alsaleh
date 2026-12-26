import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'appearance.dart';
import 'config.dart';
import 'data.dart';
import 'account_sync.dart';
import 'notifier.dart';
import 'reminders_hook.dart';
import 'splash_bridge_stub.dart' if (dart.library.js_interop) 'splash_bridge_web.dart';
import 'theme.dart';
import 'widgets.dart';
import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'i18n.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  rescheduleReminders = Notifier.apply;
  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseKey,
    // نقبل فقط رجوع الدخول برمز PKCE (code) الذي بدأه التطبيق نفسه.
    // الروابط التي تحمل توكنات جاهزة (access_token) تُرفض حتى لا يُدخِل أحدٌ المستخدمَ في حساب آخر.
    authOptions: FlutterAuthClientOptions(
      detectSessionInUriPredicate: (uri) =>
          uri.queryParameters.containsKey('code') &&
          !uri.queryParameters.containsKey('access_token') &&
          !uri.fragment.contains('access_token'),
    ),
  );
  await loadThemeMode();
  await loadLang();
  try {
    bootGreetName = (await SharedPreferences.getInstance()).getString('greet_name');
  } catch (_) {}
  runApp(App());
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: appLang,
      builder: (_, lang, __) => ValueListenableBuilder<ThemeMode>(
      valueListenable: appThemeMode,
      builder: (_, mode, __) => MaterialApp(
      title: tr('الرفيق الصالح'),
      debugShowCheckedModeBanner: false,
      locale: Locale(lang),
      supportedLocales: [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      themeMode: mode,
      home: Root(),
    ),
    ),
    );
  }
}

class Root extends StatefulWidget {
  const Root({super.key});

  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  SharedPreferences? prefs;
  String? start;
  bool ready = false;
  bool reveal = false; // يُبنى التطبيق تحت شاشة البداية
  bool splash = !kIsWeb; // شاشة البداية فوق التطبيق حتى تنفتح حلقتها
  bool signedIn = true;
  bool onboard = false;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final p = await SharedPreferences.getInstance();
    // جدولة التذكيرات في الخلفية حتى لا تؤخر ظهور التطبيق.
    unawaited(Notifier.apply(p));
    if (!(p.getBool('n_asked') ?? false)) {
      await Notifier.askPermission();
      await p.setBool('n_asked', true);
    }
    var ok = true;
    try {
      final auth = Supabase.instance.client.auth;
      if (auth.currentSession == null) {
        await auth.signInAnonymously();
      }
    } catch (_) {
      ok = false; // القراءة تشتغل بدون دخول. المجموعات تحتاجه.
    }
    // متابعة الدخول وتغيّره قبل الدخول إلى التطبيق (الدخول إلزامي)
    AccountSync.start(p);
    String? s;
    if (kIsWeb) s = parseCode(Uri.base.queryParameters['g'] ?? '');
    // رابط الدعوة يُحفظ، لأن الرجوع من صفحة Google يأتي بلا رمز المجموعة
    if (s != null) {
      await p.setString('pending_invite', s);
    } else {
      s = p.getString('pending_invite');
    }
    // الجولة التعريفية أول مرة فقط، ولا تظهر لمن جاء برابط دعوة أو لمن يستخدم التطبيق من قبل.
    final fresh = !(p.getBool('onboarded') ?? false) &&
        s == null &&
        p.getString('last') == null &&
        p.getInt('pw_ppd') == null &&
        p.getString('tasks') == null;
    if (!fresh) await p.setBool('onboarded', true);
    if (!mounted) return;
    setState(() {
      onboard = fresh;
      prefs = p;
      start = s; // رابط دعوة فقط. غير ذلك يفتح التطبيق دائماً على الرئيسية
      signedIn = ok;
      ready = true;
      if (kIsWeb) reveal = true; // شاشة HTML تغطي التطبيق حتى تكتمل حركتها
    });
    if (kIsWeb) WidgetsBinding.instance.addPostFrameCallback((_) => splashAppReady());
  }

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.expand, children: [
      if (reveal)
        // يُعاد البناء عند كل تغيّر في حالة الحساب
        ValueListenableBuilder<int>(
          key: ValueKey('app'),
          valueListenable: accountTick,
          builder: (_, __, ___) => _body(),
        ),
      if (splash || !reveal)
        BootSplash(
          key: ValueKey('boot'),
          ready: ready,
          onReveal: () => setState(() => reveal = true),
          onDone: () => setState(() => splash = false),
        ),
    ]);
  }

  Widget _body() {
    // التصفّح متاح للجميع، والدخول يُطلب عند القراءة أو الختمة أو المجموعات (requireSignIn / SignInGate).
    // رابط الدعوة يبقى محفوظاً فقط أثناء الذهاب لصفحة Google والعودة منها.
    if (!onboard && prefs?.getString('pending_invite') != null &&
        (AccountSync.signedIn || !(prefs!.getBool('oauth_pending') ?? false))) {
      prefs!.remove('pending_invite');
    }
    return AnimatedSwitcher(
      duration: Duration(milliseconds: 450),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: onboard
          ? OnboardingScreen(
              key: ValueKey('onboarding'),
              onDone: () {
                prefs!.setBool('onboarded', true);
                setState(() => onboard = false);
              },
            )
          // لو فشل الدخول نفتح بدون مجموعة.
          : HomeShell(
              key: ValueKey('app-${appLang.value}'),
              prefs: prefs!,
              initialCode: start,
              onInviteOpened: () => start = null, // تبديل اللغة يعيد بناء الشاشة، فلا تُفتح المجموعة مرة ثانية
            ),
    );
  }
}

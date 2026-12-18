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
import 'widgets.dart';
import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'i18n.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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

ThemeData _theme(Brightness b) {
  final light = b == Brightness.light;
  var cs = ColorScheme.fromSeed(seedColor: Color(0xFF2D6A4F), brightness: b);
  if (light) {
    cs = cs.copyWith(
      primary: Color(0xFF2D6A4F),
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFE4EFE8),
      onPrimaryContainer: Color(0xFF1B4332),
      secondary: Color(0xFFA9842F),
      secondaryContainer: Color(0xFFF4ECD8),
      onSecondaryContainer: Color(0xFF4A3B12),
      surface: Color(0xFFFBF7EE),
      surfaceContainerHighest: Color(0xFFEFE9DB),
      outlineVariant: Color(0xFFE8E0CF),
    );
  } else {
    // رمادي داكن دافئ بدل الأسود الحاد.
    cs = cs.copyWith(
      primary: Color(0xFF8CC7A8),
      onPrimary: Color(0xFF0F2A1E),
      primaryContainer: Color(0xFF2F3A33),
      onPrimaryContainer: Color(0xFFD6EADD),
      secondary: Color(0xFFD9BC7A),
      secondaryContainer: Color(0xFF3A3326),
      onSecondaryContainer: Color(0xFFF1E3C2),
      surface: Color(0xFF1E1D1B),
      onSurface: Color(0xFFE8E4DC),
      onSurfaceVariant: Color(0xFFB9B3A8),
      surfaceContainerLow: Color(0xFF282725),
      surfaceContainer: Color(0xFF2C2B28),
      surfaceContainerHighest: Color(0xFF353330),
      outline: Color(0xFF7E786E),
      outlineVariant: Color(0xFF3D3B37),
    );
  }
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    fontFamily: 'Tajawal',
    scaffoldBackgroundColor: light ? Color(0xFFFBF7EE) : Color(0xFF1E1D1B),
  );
  final tt = base.textTheme;
  return base.copyWith(
    textTheme: tt.copyWith(
      headlineMedium: tt.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
      headlineSmall: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
      titleLarge: tt.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 18),
      titleSmall: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      bodyLarge: tt.bodyLarge?.copyWith(height: 1.6),
      bodyMedium: tt.bodyMedium?.copyWith(height: 1.6),
    ),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      scrolledUnderElevation: 0,
      backgroundColor: light ? Color(0xFFFFFCF5) : Color(0xFF282725),
      surfaceTintColor: Colors.transparent,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: light ? Color(0xFFFFFCF5) : Color(0xFF282725),
      surfaceTintColor: Colors.transparent,
      indicatorColor: cs.primaryContainer,
      indicatorShape: StadiumBorder(),
      iconTheme: WidgetStateProperty.resolveWith((st) => IconThemeData(
            color: st.contains(WidgetState.selected) ? cs.primary : cs.onSurfaceVariant,
          )),
      labelTextStyle: WidgetStateProperty.resolveWith((st) => TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 12,
            fontWeight: st.contains(WidgetState.selected) ? FontWeight.bold : FontWeight.w500,
          )),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: light ? Color(0xFFF3EDDF) : cs.surfaceContainerHighest,
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: cs.primary, width: 1.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Color(0xFF1B4332),
      contentTextStyle: TextStyle(fontFamily: 'Tajawal', color: Colors.white, fontSize: 15),
      actionTextColor: Color(0xFFE8D9A8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    pageTransitionsTheme: PageTransitionsTheme(builders: {
      for (final p in TargetPlatform.values) p: FadeForwardsPageTransitionsBuilder(),
    }),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        textStyle: TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w700, fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        animationDuration: Duration(milliseconds: 200),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        textStyle: TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w700, fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        animationDuration: Duration(milliseconds: 200),
      ),
    ),
  );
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
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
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
  bool signedIn = true;
  bool onboard = false;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    // على الويب شاشة التحميل في HTML، فلا انتظار إضافي
    final minShow = Future.delayed(Duration(milliseconds: kIsWeb ? 0 : 1600));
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
    await minShow;
    if (!mounted) return;
    setState(() {
      onboard = fresh;
      prefs = p;
      start = s ?? p.getString('last');
      signedIn = ok;
      ready = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    // تلاشي ناعم من شاشة التحميل إلى التطبيق.
    // يُعاد البناء عند كل تغيّر في حالة الحساب
    return ValueListenableBuilder<int>(
      valueListenable: accountTick,
      builder: (_, __, ___) => _body(),
    );
  }

  Widget _body() {
    // التصفّح متاح للجميع، والدخول يُطلب عند القراءة أو الختمة أو المجموعات (requireSignIn / SignInGate).
    // رابط الدعوة يبقى محفوظاً فقط أثناء الذهاب لصفحة Google والعودة منها.
    if (ready && !onboard && prefs?.getString('pending_invite') != null &&
        (AccountSync.signedIn || !(prefs!.getBool('oauth_pending') ?? false))) {
      prefs!.remove('pending_invite');
    }
    return AnimatedSwitcher(
      duration: Duration(milliseconds: 450),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: !ready
          ? BootSplash(key: ValueKey('boot'))
          : onboard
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
            ),
    );
  }
}

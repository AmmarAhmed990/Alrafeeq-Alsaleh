import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'appearance.dart';
import 'config.dart';
import 'data.dart';
import 'notifier.dart';
import 'widgets.dart';
import 'screens/home_shell.dart';
import 'i18n.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseKey);
  await loadThemeMode();
  await loadLang();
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
      surface: Color(0xFFFAF9F6),
      outlineVariant: Color(0xFFE8E4DA),
    );
  }
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    fontFamily: 'Tajawal',
    scaffoldBackgroundColor: light ? Color(0xFFFAF9F6) : null,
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
      backgroundColor: light ? Colors.white : null,
      surfaceTintColor: Colors.transparent,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: light ? Colors.white : null,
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
      fillColor: light ? Color(0xFFF3F1EA) : cs.surfaceContainerHighest,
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

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final minShow = Future.delayed(Duration(milliseconds: 1600));
    final p = await SharedPreferences.getInstance();
    await Notifier.apply(p);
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
    String? s;
    if (kIsWeb) s = parseCode(Uri.base.queryParameters['g'] ?? '');
    await minShow;
    if (!mounted) return;
    setState(() {
      prefs = p;
      start = s ?? p.getString('last');
      signedIn = ok;
      ready = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    // تلاشي ناعم من شاشة التحميل إلى التطبيق.
    return AnimatedSwitcher(
      duration: Duration(milliseconds: 450),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: !ready
          ? BootSplash(key: ValueKey('boot'))
          // لو فشل الدخول نفتح بدون مجموعة.
          : HomeShell(
              key: ValueKey('app-${appLang.value}'),
              prefs: prefs!,
              initialCode: signedIn ? start : null,
            ),
    );
  }
}

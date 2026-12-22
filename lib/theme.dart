import 'package:flutter/material.dart';

/// ثيم التطبيق (مشترك مع نسخة الكمبيوتر).
ThemeData appTheme(Brightness b) {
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
    visualDensity: VisualDensity.standard,
    colorScheme: cs,
    fontFamily: 'Tajawal',
    scaffoldBackgroundColor: light ? Color(0xFFFBF7EE) : Color(0xFF1E1D1B),
  );
  final tt = base.textTheme;
  return base.copyWith(
    textTheme: tt.copyWith(
      headlineMedium: tt.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
      headlineSmall: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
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
            fontWeight: st.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w400,
          )),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: light ? Color(0xFFF3EDDF) : cs.surfaceContainerHighest,
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: cs.primary, width: 1.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Color(0xFF1B4332),
      contentTextStyle: TextStyle(fontFamily: 'Tajawal', color: Colors.white, fontSize: 15),
      actionTextColor: Color(0xFFE8D9A8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    pageTransitionsTheme: PageTransitionsTheme(builders: {
      for (final p in TargetPlatform.values) p: FadeForwardsPageTransitionsBuilder(),
    }),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        side: WidgetStatePropertyAll(BorderSide(color: cs.onSurface.withOpacity(0.16))),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: Size(64, 48),
        textStyle: TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w700, fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        animationDuration: Duration(milliseconds: 200),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: Size(64, 44),
        side: BorderSide(color: cs.onSurface.withOpacity(0.16)),
        textStyle: TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w500, fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        animationDuration: Duration(milliseconds: 200),
      ),
    ),
  );
}

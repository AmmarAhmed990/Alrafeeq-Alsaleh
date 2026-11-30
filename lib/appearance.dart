import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// الوضع الفاتح أو الداكن. الافتراضي فاتح، واختيار المستخدم يُحفظ على الجهاز.
final ValueNotifier<ThemeMode> appThemeMode = ValueNotifier(ThemeMode.light);

Future<void> loadThemeMode() async {
  try {
    final p = await SharedPreferences.getInstance();
    appThemeMode.value = p.getString('theme') == 'dark' ? ThemeMode.dark : ThemeMode.light;
  } catch (_) {}
}

Future<void> setThemeMode(ThemeMode m) async {
  appThemeMode.value = m;
  try {
    final p = await SharedPreferences.getInstance();
    await p.setString('theme', m == ThemeMode.dark ? 'dark' : 'light');
  } catch (_) {}
}

/// مفتاح صغير بخيارين: فاتح وداكن.
class ThemeSwitch extends StatelessWidget {
  const ThemeSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: appThemeMode,
      builder: (_, mode, __) {
        final dark = mode == ThemeMode.dark;
        Widget opt(bool isDark, IconData icon, String label) {
          final sel = dark == isDark;
          return Semantics(
            button: true,
            selected: sel,
            label: label,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => setThemeMode(isDark ? ThemeMode.dark : ThemeMode.light),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                width: 40,
                height: 36,
                decoration: BoxDecoration(
                  color: sel ? cs.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Tooltip(
                  message: label,
                  child: Icon(icon, size: 20, color: sel ? cs.onPrimary : cs.onSurfaceVariant),
                ),
              ),
            ),
          );
        }

        return Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withOpacity(0.7),
            borderRadius: BorderRadius.circular(23),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            opt(false, Icons.light_mode_outlined, 'الوضع الفاتح'),
            opt(true, Icons.dark_mode_outlined, 'الوضع الداكن'),
          ]),
        );
      },
    );
  }
}

/// يضع المفتاح أعلى يسار الصفحة (نهاية السطر في الواجهة العربية).
class ThemeSwitchRow extends StatelessWidget {
  const ThemeSwitchRow({super.key});

  @override
  Widget build(BuildContext context) =>
      const Align(alignment: AlignmentDirectional.centerEnd, child: ThemeSwitch());
}

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'reminders_hook.dart';
import 'i18n.dart';
import 'responsive.dart';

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
              borderRadius: BorderRadius.circular(8),
              onTap: () => setThemeMode(isDark ? ThemeMode.dark : ThemeMode.light),
              child: AnimatedContainer(
                duration: Duration(milliseconds: 200),
                curve: Curves.easeOut,
                width: 40,
                height: 36,
                decoration: BoxDecoration(
                  color: sel ? cardColor(context) : Colors.transparent,
                  border: Border.all(color: sel ? cs.onSurface.withOpacity(0.10) : Colors.transparent),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Tooltip(
                  message: label,
                  child: Icon(icon, size: 20, color: sel ? cs.primary : cs.onSurfaceVariant),
                ),
              ),
            ),
          );
        }

        return Container(
          padding: EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withOpacity(0.7),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            opt(false, Icons.light_mode_outlined, tr('الوضع الفاتح')),
            opt(true, Icons.dark_mode_outlined, tr('الوضع الداكن')),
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
      Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          LangSwitch(),
          SizedBox(width: 8),
          ThemeSwitch(),
        ]),
      );
}

/// مفتاح اللغة بخيارين: العربية والإنجليزية.
class LangSwitch extends StatelessWidget {
  const LangSwitch({super.key});

  Future<void> _set(String l) async {
    await setLang(l);
    try {
      final p = await SharedPreferences.getInstance();
      await rescheduleReminders(p); // نصوص التذكيرات باللغة الجديدة
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<String>(
      valueListenable: appLang,
      builder: (_, lang, __) {
        Widget opt(String code, String label, String semantic) {
          final sel = lang == code;
          return Semantics(
            button: true,
            selected: sel,
            label: semantic,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _set(code),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                width: 40,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: sel ? cardColor(context) : Colors.transparent,
                  border: Border.all(color: sel ? cs.onSurface.withOpacity(0.10) : Colors.transparent),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: sel ? cs.primary : cs.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          );
        }

        return Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withOpacity(0.7),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            opt('ar', 'ع', 'العربية'),
            opt('en', 'EN', 'English'),
          ]),
        );
      },
    );
  }
}

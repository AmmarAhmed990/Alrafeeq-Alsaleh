import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';
import 'i18n.dart';

/// زر «حمّل نسخة الكمبيوتر» في بطاقة المواقيت: لزوار الموقع من ويندوز فقط، لأن البرنامج لا يعمل على غيره.
class DesktopDownloadButton extends StatelessWidget {
  const DesktopDownloadButton({super.key});

  static bool get show => kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  @override
  Widget build(BuildContext context) {
    if (!show) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
        onPressed: () => _info(context),
        icon: const Icon(Icons.desktop_windows_outlined, size: 18),
        label: Text(tr('حمّل نسخة الكمبيوتر')),
      ),
    );
  }

  Future<void> _info(BuildContext context) async {
    final cs = Theme.of(context).colorScheme;
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: Icon(Icons.desktop_windows_outlined, color: cs.primary),
        title: Text(tr('نسخة الكمبيوتر (ويندوز)')),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('مواقيت الصلاة وتنبيهاتها فقط، وتصلك والبرنامج مغلق.')),
            const SizedBox(height: 12),
            Text(
              tr('قد يعرض ويندوز تحذيراً عند التثبيت لأن البرنامج غير موقّع بشهادة. للمتابعة اضغط More info ثم Run anyway.'),
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: Text(tr('تحميل'))),
        ],
      ),
    );
    // ملف مرفق: يبدأ التحميل والصفحة تبقى مفتوحة
    if (go == true) await launchUrl(Uri.parse(windowsAppUrl), webOnlyWindowName: '_self');
  }
}

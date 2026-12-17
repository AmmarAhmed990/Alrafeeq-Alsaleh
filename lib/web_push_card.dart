import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';
import 'notifier.dart';
import 'web_push.dart';
import 'widgets.dart';

/// تفعيل إشعارات الويب على هذا الجهاز (للموقع فقط).
/// [compact] = true في الرئيسية: تظهر فقط إذا لم تُفعّل بعد، ويمكن إخفاؤها.
class WebPushCard extends StatefulWidget {
  final SharedPreferences prefs;
  final bool compact;
  final VoidCallback? onHidden;
  const WebPushCard({super.key, required this.prefs, this.compact = false, this.onHidden});

  /// هل تظهر بطاقة التذكير المختصرة في الرئيسية؟
  static bool showHint(SharedPreferences p) =>
      kIsWeb && const {'off', 'ios-install'}.contains(WebPush.state.value) && !(p.getBool('push_hint_hidden') ?? false);

  @override
  State<WebPushCard> createState() => _WebPushCardState();
}

class _WebPushCardState extends State<WebPushCard> {
  bool busy = false;
  SharedPreferences get p => widget.prefs;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) WebPush.refresh();
  }

  void _enable() {
    // أول سطر بلا انتظار: سفاري يُظهر نافذة الإذن فقط إذا جاء الطلب من الضغطة مباشرة.
    final f = WebPush.enable();
    setState(() => busy = true);
    f.then((ok) async {
      if (ok) await Notifier.apply(p);
      if (!mounted) return;
      setState(() => busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(ok ? tr('تم. ستصلك التذكيرات على هذا الجهاز.') : tr('لم تُفعَّل الإشعارات.'))));
    });
  }

  Future<void> _disable() async {
    setState(() => busy = true);
    await WebPush.disable();
    if (mounted) setState(() => busy = false);
  }

  void _iosSteps() {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('التذكيرات على الآيفون')),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('١. افتح الموقع في سفاري.')),
          const SizedBox(height: 6),
          Row(children: [
            Flexible(child: Text(tr('٢. اضغط زر المشاركة'))),
            const SizedBox(width: 6),
            const Icon(Icons.ios_share, size: 20),
          ]),
          const SizedBox(height: 6),
          Text(tr('٣. اختر «إضافة إلى الشاشة الرئيسية».')),
          const SizedBox(height: 6),
          Text(tr('٤. افتح التطبيق من الأيقونة الجديدة، ثم فعّل التذكيرات.')),
          const SizedBox(height: 10),
          Text(tr('يحتاج iOS 16.4 أو أحدث.'), style: Theme.of(c).textTheme.bodySmall),
        ]),
        actions: [TextButton(onPressed: () => Navigator.of(c).pop(), child: Text(tr('حسناً')))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return const SizedBox.shrink();
    return ValueListenableBuilder<String>(
      valueListenable: WebPush.state,
      builder: (context, st, _) {
        final cs = Theme.of(context).colorScheme;
        if (widget.compact) {
          if ((st != 'off' && st != 'ios-install') || (p.getBool('push_hint_hidden') ?? false)) {
            return const SizedBox.shrink();
          }
          return Panel(
            child: Row(children: [
              Icon(Icons.notifications_active_outlined, color: cs.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('لا تفوتك تذكيراتك'), style: Theme.of(context).textTheme.titleSmall),
                  Text(tr('الورد والأذكار ومواقيت الصلاة، تصلك إشعاراً.'),
                      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                ]),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: busy ? null : (st == 'ios-install' ? _iosSteps : _enable),
                child: Text(tr('فعّل')),
              ),
              IconButton(
                tooltip: tr('إخفاء'),
                icon: const Icon(Icons.close, size: 18),
                onPressed: () async {
                  await p.setBool('push_hint_hidden', true);
                  if (mounted) setState(() {});
                  widget.onHidden?.call();
                },
              ),
            ]),
          );
        }
        final Widget body = switch (st) {
          'on' => Row(children: [
              Icon(Icons.check_circle, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(tr('الإشعارات مفعّلة على هذا الجهاز'))),
              TextButton(onPressed: busy ? null : _disable, child: Text(tr('إيقاف'))),
            ]),
          'off' => FilledButton.icon(
              onPressed: busy ? null : _enable,
              icon: const Icon(Icons.notifications_active_outlined),
              label: Text(tr('فعّل الإشعارات على هذا الجهاز')),
            ),
          'ios-install' => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(tr('لتصلك التذكيرات على الآيفون، أضف الموقع إلى الشاشة الرئيسية أولاً.')),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: _iosSteps,
                icon: const Icon(Icons.ios_share),
                label: Text(tr('كيف أضيفه؟')),
              ),
            ]),
          'denied' => Text(tr('الإشعارات مرفوضة في إعدادات المتصفح. اسمح بها من الإعدادات ثم ارجع هنا.')),
          _ => Text(tr('هذا المتصفح لا يدعم الإشعارات.')),
        };
        return Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: body);
      },
    );
  }
}

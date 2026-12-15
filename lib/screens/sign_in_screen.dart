import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../account_sync.dart';
import '../appearance.dart';
import '../config.dart';
import '../data.dart';
import '../i18n.dart';
import '../widgets.dart';

/// شاشة الدخول الإلزامية: لا يُستخدم التطبيق قبل تسجيل الدخول بحساب Google (أو Apple في الآيفون).
/// الدخول يربط الحساب بنفس المستخدم المجهول الحالي (linkIdentity)، فلا تضيع أي بيانات محلية.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  bool busy = false;

  bool get _showApple => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  Future<void> _go(Future<void> Function() signIn) async {
    setState(() => busy = true);
    try {
      await signIn();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('لم يكتمل تسجيل الدخول. حاول مرة أخرى.'))));
      }
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    void open(String page) => launchUrl(Uri.parse('$webUrl/$page'), mode: LaunchMode.externalApplication);
    Widget point(IconData icon, String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, size: 20, color: cs.onPrimaryContainer),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(tr(text), style: const TextStyle(fontSize: 15))),
          ]),
        );
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Align(alignment: AlignmentDirectional.centerEnd, child: LangSwitch()),
                const SizedBox(height: 8),
                const Center(child: Brand(size: 96)),
                const SizedBox(height: 16),
                Text(tr('الرفيق الصالح'),
                    textAlign: TextAlign.center,
                    style: GoogleFonts.amiri(fontSize: 30, fontWeight: FontWeight.bold, color: cs.primary)),
                const SizedBox(height: 4),
                Text(tr(motto), textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                const SizedBox(height: 28),
                point(Icons.groups_outlined, 'ختمة جماعية مع أهلك وأصحابك'),
                point(Icons.cloud_done_outlined, 'وردك ومهامك محفوظة على كل أجهزتك'),
                point(Icons.auto_stories_outlined, 'أذكار بمصادرها، ومواقيت الصلاة، وأسئلة دينية'),
                const SizedBox(height: 28),
                FilledButton.icon(
                  onPressed: busy ? null : () => _go(() => AccountSync.google()),
                  icon: const Icon(Icons.account_circle_outlined),
                  label: Text(tr('المتابعة بحساب Google')),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                ),
                if (_showApple) ...[
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: busy ? null : () => _go(() => AccountSync.apple()),
                    icon: const Icon(Icons.apple),
                    label: Text(tr('المتابعة بحساب Apple')),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      backgroundColor: Colors.black,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
                ValueListenableBuilder<String?>(
                  valueListenable: AccountSync.authError,
                  builder: (_, e, __) => e == null
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(tr('لم يكتمل تسجيل الدخول. حاول مرة أخرى.'),
                              textAlign: TextAlign.center, style: TextStyle(color: cs.error)),
                        ),
                ),
                const SizedBox(height: 16),
                Text(tr('بالمتابعة توافق على سياسة الخصوصية وشروط الاستخدام. التطبيق مجاني بالكامل.'),
                    textAlign: TextAlign.center, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
                  TextButton(onPressed: () => open('privacy.html'), child: Text(tr('سياسة الخصوصية'))),
                  TextButton(onPressed: () => open('terms.html'), child: Text(tr('شروط الاستخدام'))),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

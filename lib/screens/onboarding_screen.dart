import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data.dart';
import '../i18n.dart';
import '../widgets.dart';

/// جولة تعريفية مبسطة: كل شاشة تشرح قسماً من التطبيق وأين يوجد.
/// تظهر أول مرة فقط، ويمكن إعادتها من «حسابي».
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onDone;
  const OnboardingScreen({super.key, required this.onDone});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _Step {
  final IconData icon;
  final String where, title, body;
  const _Step(this.icon, this.where, this.title, this.body);
}

const _steps = [
  _Step(Icons.home_rounded, 'الرئيسية', 'يومك في صفحة واحدة',
      'ورد اليوم ومهامك، ومواقيت الصلاة والقبلة، وآية أو حديث اليوم مع معناه.'),
  _Step(Icons.chat_bubble_rounded, 'أعلى الرئيسية', 'رفيق، مساعدك',
      'اكتب له أو تكلّم: يضيف مهامك، ويضبط تذكيراتك، ويحسب زكاتك، ويجيب أسئلتك.'),
  _Step(Icons.menu_book_rounded, 'تبويب «الورد»', 'وردك اليومي',
      'اختر كم صفحة تقرأ يومياً، ويحسب لك ورد اليوم. وإذا فاتك يوم تكمل من حيث وقفت.'),
  _Step(Icons.groups_rounded, 'تبويب «الورد»', 'اختموا معاً',
      'أنشئ ختمة جماعية مع أهلك أو انضم برابط. اضغط «أنهيت وردي» فتظهر علامة صح، وذكّر من تأخر.'),
  _Step(Icons.auto_stories_rounded, 'تبويب «سور القرآن»', 'المصحف كاملاً',
      'اقرأ أي سورة مع تلاوة الشيخ علي جابر والتفسير الميسر، واحفظ الآيات مع ملاحظاتك.'),
  _Step(Icons.quiz_rounded, 'تبويب «أسئلة دينية»', 'تعلّم وأنت تستمتع',
      'سؤال كل يوم، وأسئلة منوعة مع تلميح وشرح ومصدر لكل إجابة.'),
  _Step(Icons.person_rounded, 'تبويب «حسابي»', 'حسابك وتذكيراتك',
      'اسمك والتذكيرات واللغة والمظهر، وبياناتك محفوظة على كل أجهزتك.'),
];

class _OnboardingScreenState extends State<OnboardingScreen> {
  final ctrl = PageController();
  int page = 0;

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    final text = '${tr('تعال نختم القرآن معاً على تطبيق «الرفيق الصالح»: صفحات قليلة كل يوم، وكل واحد يشجع الثاني.')}\n$webUrl';
    final ok = await launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'),
        mode: LaunchMode.externalApplication);
    if (!ok) {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('نُسخت الدعوة'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final last = page == _steps.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(onPressed: widget.onDone, child: Text(tr('تخطٍّ'))),
              ),
              Expanded(
                child: PageView.builder(
                  controller: ctrl,
                  itemCount: _steps.length,
                  onPageChanged: (i) => setState(() => page = i),
                  itemBuilder: (_, i) {
                    final s = _steps[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        if (i == 0) ...[const Brand(size: 72), const SizedBox(height: 28)],
                        Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(color: cs.primaryContainer, shape: BoxShape.circle),
                          child: Icon(s.icon, size: 60, color: cs.primary),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: cs.secondaryContainer,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(tr(s.where),
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cs.onSecondaryContainer)),
                        ),
                        const SizedBox(height: 12),
                        Text(tr(s.title),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.amiri(fontSize: 28, fontWeight: FontWeight.bold, color: cs.primary)),
                        const SizedBox(height: 12),
                        Text(tr(s.body),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
                        if (i == _steps.length - 1) ...[
                          const SizedBox(height: 20),
                          Text(tr(motto),
                              textAlign: TextAlign.center,
                              style: GoogleFonts.amiri(fontSize: 18, color: cs.secondary, fontWeight: FontWeight.bold)),
                        ],
                      ]),
                    );
                  },
                ),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < _steps.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == page ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == page ? cs.primary : cs.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: last
                        ? widget.onDone
                        : () => ctrl.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
                    child: Text(last ? tr('ابدأ') : tr('التالي')),
                  ),
                  if (last) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                      onPressed: _share,
                      icon: const Icon(Icons.share_outlined),
                      label: Text(tr('شارك الفكرة مع من تحب')),
                    ),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

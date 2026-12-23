import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:google_fonts/google_fonts.dart';

import 'data.dart';
import 'responsive.dart';
import 'splash_art.dart';
import 'i18n.dart';

/// صفحة بعرض أقصى مريح. في الشاشات العريضة تُوزَّع البطاقات على عمودين
/// (أول [span] عناصر تبقى بعرض كامل فوق الأعمدة).
class PageColumn extends StatelessWidget {
  final List<Widget> children;
  final double maxWidth;
  final bool twoColumn;
  final int span;
  final List<Widget> footer;
  const PageColumn({
    super.key,
    required this.children,
    this.footer = const [],
    this.maxWidth = 760,
    this.twoColumn = false,
    this.span = 0,
  });

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final pad = wide ? 32.0 : 16.0;
    final gap = wide ? 28.0 : 22.0;

    Widget body;
    if (wide && twoColumn) {
      final top = children.take(span).toList();
      final rest = children.skip(span).toList();
      final left = <Widget>[], right = <Widget>[];
      for (var i = 0; i < rest.length; i++) {
        (i.isEven ? left : right).add(rest[i]);
      }
      Widget col(List<Widget> l) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < l.length; i++) ...[
                if (i > 0) SizedBox(height: gap),
                l[i],
              ],
            ],
          );
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final t in top) ...[t, SizedBox(height: gap)],
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: col(left)),
          SizedBox(width: gap),
          Expanded(child: col(right)),
        ]),
        for (final f in footer) ...[SizedBox(height: gap), f],
      ]);
    } else {
      final all = [...children, ...footer];
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < all.length; i++) ...[
          if (i > 0) SizedBox(height: gap),
          all[i],
        ],
      ]);
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(pad, pad, pad, pad + 80),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: (twoColumn && wide) ? kContentMax : maxWidth),
            child: body,
          ),
        ),
      ),
    );
  }
}

class BannerBox extends StatelessWidget {
  final String text;
  const BannerBox(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.tertiaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        Icon(Icons.notifications_active_outlined, color: cs.onTertiaryContainer),
        SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: cs.onTertiaryContainer, fontWeight: FontWeight.w500),
          ),
        ),
      ]),
    );
  }
}

/// بطاقة المحتوى: سطح أعلى من الخلفية بخط رفيع. ثابتة، لأنها لا تُضغط.
class Panel extends StatelessWidget {
  final Widget child;
  const Panel({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: cardColor(context),
          borderRadius: BorderRadius.circular(kRadius),
          border: hairline(context),
          boxShadow: softShadow(),
        ),
        child: child,
      );
}

/// رقم داخل نجمة ثمانية (ربع الحزب ۞): العلامة المميزة للتطبيق، للسور والخطوات.
class StarNumber extends StatelessWidget {
  final String text;
  final double size;
  final IconData? icon; // أيقونة بدل الرقم (الجولة التعريفية)
  const StarNumber(this.text, {super.key, this.size = 40, this.icon});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      painter: _StarPainter(icon == null ? null : cs.primaryContainer, cs.primary.withOpacity(icon == null ? 0.7 : 0)),
      child: SizedBox(
        width: size,
        height: size,
        child: Center(
          child: icon != null
              ? Icon(icon, size: size * 0.38, color: cs.primary)
              : Text(text, style: TextStyle(fontSize: 13, height: 1.2, fontWeight: FontWeight.w500, color: cs.onSurface)),
        ),
      ),
    );
  }
}

class _StarPainter extends CustomPainter {
  final Color? fill;
  final Color line;
  _StarPainter(this.fill, this.line);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2 - 1;
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final a = i * math.pi / 8, k = i.isEven ? r : r * 0.8;
      final o = c + Offset(math.cos(a) * k, math.sin(a) * k);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    path.close();
    if (fill != null) canvas.drawPath(path, Paint()..color = fill!);
    canvas.drawPath(path, Paint()..color = line..style = PaintingStyle.stroke..strokeWidth = 1.2..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_StarPainter o) => o.fill != fill || o.line != line;
}

/// بطاقة ناعمة بدون حشوة (للقوائم).
class SoftCard extends StatelessWidget {
  final Widget child;
  const SoftCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor(context),
        borderRadius: BorderRadius.circular(kRadius),
        border: hairline(context),
        boxShadow: softShadow(),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

/// شعار التطبيق المربع بزوايا دائرية.
class Brand extends StatelessWidget {
  final double size;
  const Brand({super.key, this.size = 56});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: tr('شعار الرفيق الصالح'),
      image: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.26),
        child: Image.asset('assets/icon/brand.png', width: size, height: size, fit: BoxFit.cover),
      ),
    );
  }
}

/// يشرح فكرة الختمة الجماعية ومميزاتها في نافذة سفلية.
Future<void> showKhatmaInfo(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  final tt = Theme.of(context).textTheme;
  Widget point(IconData icon, String title, String body) => Padding(
        padding: EdgeInsets.only(bottom: 16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 20, color: cs.primary),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontWeight: FontWeight.w500)),
              Text(body, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 15)),
            ]),
          ),
        ]),
      );
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: cardColor(context),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('ما هي الختمة الجماعية؟'),
                style: GoogleFonts.amiri(fontSize: 24, fontWeight: FontWeight.bold, color: cs.primary)),
            SizedBox(height: 8),
            Text(
              tr('تختم القرآن مع أهلك أو أصحابك: يقرأ الجميع ورداً يومياً صغيراً، وتشجّعون بعضكم حتى تكتمل الختمة. الصحبة الصالحة تعينك على الاستمرار.'),
              style: tt.bodyLarge,
            ),
            SizedBox(height: 20),
            point(Icons.group_add_outlined, tr('أنشئ مجموعة'),
                tr('سمِّ المجموعة وحدد عدد الصفحات اليومية، مثلاً ٤ صفحات.')),
            point(Icons.share_outlined, tr('ادعُ أصحابك'),
                tr('شارك الرمز أو الرابط مع من تحب، من أي تطبيق. في المجموعة الخاصة يوافق المضيف على من ينضم، وفي العامة ينضم مباشرة.')),
            point(Icons.menu_book_outlined, tr('اقرأ ورد اليوم'),
                tr('افتح الورد داخل التطبيق واستمع للتلاوة، ثم اضغط «أنهيت وردي».')),
            point(Icons.check_circle_outline, tr('علامة صح بجانب اسمك'),
                tr('يرى الجميع من أنهى ورده اليوم، فيتشجع الباقون.')),
            point(Icons.notifications_active_outlined, tr('ذكّر من تأخر'),
                tr('بزر «ذكّره» يصل لصاحبك تذكير لطيف يعيده للورد.')),
            point(Icons.timeline_outlined, tr('تابع التقدم'),
                tr('تعرف متى تكتمل الختمة وكم قرأتم معاً.')),
            SizedBox(height: 8),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              style: FilledButton.styleFrom(minimumSize: Size.fromHeight(50)),
              child: Text(tr('فهمت')),
            ),
          ]),
        ),
      ),
    ),
  );
}

/// اختيار نوع المجموعة: خاصة (بموافقة المضيف) أو عامة (انضمام مباشر بالرابط).
class PrivacyChoice extends StatelessWidget {
  final bool value; // true = عامة
  final ValueChanged<bool> onChanged;
  const PrivacyChoice({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget opt(bool pub, IconData icon, String title, String sub) {
      final sel = value == pub;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => onChanged(pub),
          child: AnimatedContainer(
            duration: Duration(milliseconds: 180),
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: sel ? cs.primaryContainer : Colors.transparent,
              border: Border.all(color: sel ? cs.primary : cs.outlineVariant, width: sel ? 1.6 : 1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(icon, size: 20, color: sel ? cs.primary : cs.onSurfaceVariant),
                SizedBox(width: 8),
                Text(title, style: TextStyle(fontWeight: FontWeight.w500, color: sel ? cs.primary : cs.onSurface)),
              ]),
              SizedBox(height: 4),
              Text(sub, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
            ]),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(tr('نوع المجموعة'), style: TextStyle(fontWeight: FontWeight.w500)),
      SizedBox(height: 8),
      Row(children: [
        opt(false, Icons.lock_outline, tr('خاصة'), tr('المضيف يوافق على كل من يطلب الانضمام')),
        SizedBox(width: 12),
        opt(true, Icons.public, tr('عامة'), tr('كل من معه الرابط ينضم مباشرة')),
      ]),
    ]);
  }
}

/// زر صغير «ما هي الختمة الجماعية؟».
class KhatmaInfoChip extends StatelessWidget {
  const KhatmaInfoChip({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ActionChip(
      avatar: Icon(Icons.help_outline, size: 18, color: cs.primary),
      label: Text(tr('ما هي الختمة الجماعية؟')),
      side: BorderSide(color: cs.outlineVariant),
      backgroundColor: cardColor(context),
      shape: StadiumBorder(),
      onPressed: () => showKhatmaInfo(context),
    );
  }
}

/// العبارة التحفيزية.
class MottoCard extends StatelessWidget {
  const MottoCard({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (!isWide(context)) {
      return Container(
        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: cs.secondaryContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Flexible(
            child: Text(
              tr(motto),
              textAlign: TextAlign.center,
              style: GoogleFonts.amiri(
                fontSize: 18,
                height: 1.6,
                fontWeight: FontWeight.bold,
                color: cs.onSecondaryContainer,
              ),
            ),
          ),
        ]),
      );
    }
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      decoration: BoxDecoration(
        color: cs.secondaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(children: [
        Text(
          tr(motto),
          textAlign: TextAlign.center,
          style: GoogleFonts.amiri(
            fontSize: 22,
            height: 1.7,
            fontWeight: FontWeight.bold,
            color: cs.onSecondaryContainer,
          ),
        ),
      ]),
    );
  }
}

/// نقاط آخر سبعة أيام: on / miss / now / na
class DotsRow extends StatelessWidget {
  final List<String> states;
  const DotsRow(this.states, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final s in states)
          Container(
            width: 9,
            height: 9,
            margin: EdgeInsets.only(left: 4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: s == 'on' ? cs.primary : Colors.transparent,
              border: Border.all(
                width: 1.5,
                color: s == 'on'
                    ? cs.primary
                    : s == 'now'
                        ? cs.primary
                        : s == 'miss'
                            ? cs.outline
                            : cs.outlineVariant,
              ),
            ),
          ),
      ],
    );
  }
}

/// شاشة تحميل ناعمة: صورة متحركة (assets/loading/loading.gif) إن وُجدت،
/// وإلا شعار التطبيق ينبض بهدوء. تظهر بتلاشي تدريجي.
class LoadingView extends StatefulWidget {
  final double size;
  final String? message;
  final bool showMotto;
  const LoadingView({super.key, this.size = 96, this.message, this.showMotto = false});


  @override
  State<LoadingView> createState() => _LoadingViewState();
}

class _LoadingViewState extends State<LoadingView> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pulse = AnimatedBuilder(
      animation: c,
      builder: (_, child) {
        final t = Curves.easeInOut.transform(c.value);
        return Opacity(
          opacity: 0.65 + 0.35 * t,
          child: Transform.scale(scale: 0.94 + 0.06 * t, child: child),
        );
      },
      child: Brand(size: widget.size),
    );
    final visual = pulse;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 350),
      curve: Curves.easeOut,
      builder: (_, v, child) => Opacity(opacity: v, child: child),
      child: Semantics(
        label: widget.message ?? tr('جاري التحميل'),
        liveRegion: true,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          visual,
          if (widget.message != null) ...[
            SizedBox(height: 16),
            Text(widget.message!, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 15)),
          ],
          if (widget.showMotto) ...[
            SizedBox(height: 20),
            Text(tr(motto),
                textAlign: TextAlign.center,
                style: GoogleFonts.amiri(
                    fontSize: 20, fontWeight: FontWeight.bold, color: cs.primary)),
          ],
        ]),
      ),
    );
  }
}

/// الاسم الأول للمستخدم المسجّل، يُقرأ في main قبل التشغيل لتحية شاشة التحميل.
String? bootGreetName;

/// «صباح الخير يا فلان» أو «مساء الخير يا فلان» حسب الوقت.
String? greetingFor(String? name) {
  if (name == null || name.trim().isEmpty) return null;
  final h = DateTime.now().hour;
  final g = h >= 4 && h < 12 ? tr('صباح الخير') : tr('مساء الخير');
  return trf('{0} يا {1}', [g, name.trim()]);
}

/// شاشة البداية «حلقة الختمة». تُعرض الحركة كاملة دائماً، ثم تنتظر [ready]، ثم تتسع الحلقة وتفتح التطبيق.
/// في الويب تعرض الحركة شاشة HTML (tools/splash.html)، فهنا آخر لقطة منها فقط.
class BootSplash extends StatefulWidget {
  final bool ready;

  /// اكتملت الحركة والتطبيق جاهز: يُبنى التطبيق تحت الشاشة.
  final VoidCallback? onReveal;

  /// انفتحت الحلقة كاملة: تُزال الشاشة.
  final VoidCallback? onDone;
  const BootSplash({super.key, this.ready = false, this.onReveal, this.onDone});

  @override
  State<BootSplash> createState() => _BootSplashState();
}

class _BootSplashState extends State<BootSplash> with SingleTickerProviderStateMixin {
  late final Ticker ticker;
  Duration last = Duration.zero;
  double t = 0, hold = 0;
  bool still = false, revealed = false;

  @override
  void initState() {
    super.initState();
    ticker = createTicker(_tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    still = MediaQuery.disableAnimationsOf(context);
    if (kIsWeb) {
      t = splashEnd;
    } else if (!ticker.isActive) {
      ticker.start();
    }
  }

  void _tick(Duration now) {
    // الزمن بخطوات صغيرة: إذا انشغل الجهاز بتشغيل التطبيق تتمهّل الحركة ولا تقفز.
    final dt = math.min(.05, (now - last).inMicroseconds / 1e6);
    last = now;
    setState(() {
      if (still) t = splashEnd;
      if (t < splashEnd) {
        t = math.min(splashEnd, t + dt);
      } else if (!widget.ready || (still && hold < 1.5)) {
        hold += dt;
      } else if (revealed) {
        t += still ? splashOpen : dt;
      }
    });
    if (t < splashEnd || !widget.ready || (still && hold < 1.5)) return;
    if (!revealed) {
      revealed = true;
      widget.onReveal?.call();
    } else if (t >= splashEnd + splashOpen) {
      ticker.stop();
      widget.onDone?.call();
    }
  }

  @override
  void dispose() {
    ticker.dispose();
    super.dispose();
  }

  Widget _line(double top, double start, String text, TextStyle style, {TextDirection? dir}) {
    final v = splashOut(splashPart(t, start, .55));
    return Positioned(
      top: top,
      left: 16,
      right: 16,
      child: Opacity(
        opacity: v * (1 - splashPart(t, splashEnd, .25)),
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - v)),
          child: Text(text, textAlign: TextAlign.center, textDirection: dir, style: style),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final greet = greetingFor(bootGreetName);
    return AbsorbPointer(
      child: Semantics(
        label: tr('جاري التحميل'),
        liveRegion: true,
        child: Material(
          type: MaterialType.transparency,
          child: LayoutBuilder(builder: (_, box) {
            final size = box.biggest, r = splashRadius(size), cy = size.height * .45;
            return CustomPaint(
              painter: SplashPainter(t, hold),
              child: Stack(children: [
                if (greet != null)
                  _line(cy + r * .3, 2.3, greet,
                      TextStyle(fontSize: math.max(15, r * .118), height: 1.5, fontWeight: FontWeight.w700, color: Color(0xFFF3EAD3))),
                _line(cy + r + 30, 2.5, 'أحب الأعمال إلى الله أدومها وإن قلّ',
                    TextStyle(fontSize: 16, height: 1.6, color: Color(0xFFC9C2AC)), dir: TextDirection.rtl),
              ]),
            );
          }),
        ),
      ),
    );
  }
}

/// بطاقة قابلة للضغط: ترتفع عند مرور الفأرة، وتنكمش قليلاً عند الضغط.
class LiftTile extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final EdgeInsetsGeometry padding;
  const LiftTile({
    super.key,
    required this.child,
    this.onTap,
    this.color,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  State<LiftTile> createState() => _LiftTileState();
}

class _LiftTileState extends State<LiftTile> {
  bool hover = false, down = false;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(kRadius);
    return MouseRegion(
      cursor: widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() {
        hover = false;
        down = false;
      }),
      child: AnimatedScale(
        scale: down ? 0.98 : 1,
        duration: Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: Duration(milliseconds: 200),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: widget.color ?? cardColor(context),
            borderRadius: r,
            border: hairline(context),
            boxShadow: softShadow(hover: hover),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: r,
            child: InkWell(
              borderRadius: r,
              onTap: widget.onTap,
              onTapDown: (_) => setState(() => down = true),
              onTapUp: (_) => setState(() => down = false),
              onTapCancel: () => setState(() => down = false),
              child: Padding(padding: widget.padding, child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}

/// حلقة مقسَّمة بعدد المهام: كل مهمة منجزة تملأ جزءاً منها حتى تكتمل الدائرة.
class TaskRing extends StatelessWidget {
  final int total;
  final int done;
  final double size;
  const TaskRing({super.key, required this.total, required this.done, this.size = 96});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final complete = total > 0 && done >= total;
    return Semantics(
      label: trf('أنجزت {0} من {1} مهام', [arNum(done), arNum(total)]),
      child: SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: done.toDouble()),
          duration: Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => CustomPaint(
            painter: _TaskRingPainter(
              total: total,
              filled: v,
              stroke: size / 9,
              track: cs.primaryContainer,
              fill: cs.primary,
            ),
            child: Center(
              child: AnimatedSwitcher(
                duration: Duration(milliseconds: 250),
                child: complete
                    ? Icon(Icons.check_rounded, key: ValueKey('ok'), size: size * 0.42, color: cs.primary)
                    : Text(
                        trf('{0} من {1}', [arNum(done), arNum(total)]),
                        key: ValueKey('n'),
                        style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TaskRingPainter extends CustomPainter {
  final int total;
  final double filled;
  final double stroke;
  final Color track;
  final Color fill;
  _TaskRingPainter({
    required this.total,
    required this.filled,
    required this.stroke,
    required this.track,
    required this.fill,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (total <= 0) return;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final seg = 2 * math.pi / total;
    // فراغ بين الأجزاء، ويختفي إذا كثرت المهام حتى لا تصير الأجزاء نقاطاً.
    final gap = total == 1 || total > 40 ? 0.0 : math.min(0.14, seg * 0.22);
    final sweep = seg - gap;
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;
    final trackP = Paint.from(base)..color = track;
    final fillP = Paint.from(base)..color = fill;
    for (var i = 0; i < total; i++) {
      final start = -math.pi / 2 + i * seg + gap / 2;
      canvas.drawArc(rect, start, sweep, false, trackP);
      final f = (filled - i).clamp(0.0, 1.0);
      if (f > 0) canvas.drawArc(rect, start, sweep * f, false, fillP);
    }
  }

  @override
  bool shouldRepaint(_TaskRingPainter o) =>
      o.total != total || o.filled != filled || o.stroke != stroke || o.track != track || o.fill != fill;
}

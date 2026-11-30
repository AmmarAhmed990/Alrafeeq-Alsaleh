import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../data.dart';
import '../focus.dart';
import '../quran_source.dart';
import '../recitation.dart';
import '../surahs.dart';
import '../widgets.dart';

// ألوان القراءة: ورق بني فاتح هادئ وحبر بني غامق.
const _paper = Color(0xFFF1E4CC);
const _ink = Color(0xFF3E2C1C);
const _accent = Color(0xFF7A5A32);
const _band = Color(0xFFE4D2B0);

const _basmala = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ';

/// يشيل التشكيل والتطويل لمقارنة الكلمات.
String _plain(String s) =>
    s.replaceAll(RegExp(r'[ؐ-ًؚ-ٰٟۖ-ۭـ]'), '');

/// الآية الأولى في بعض المصادر تبدأ بالبسملة. نشيلها من النص ونعرضها سطر مستقل.
String _stripBasmala(String text) {
  final words = text.split(' ');
  if (words.length > 4 && _plain(words.first).startsWith('بسم')) {
    return words.sublist(4).join(' ');
  }
  return text;
}

int _surahNumber(QuranAyah a) {
  if (a.sn > 0) return a.sn;
  var best = 0, bestLen = 0;
  final plain = _plain(a.surah);
  for (var i = 0; i < surahNames.length; i++) {
    final nm = _plain(surahNames[i]);
    if (plain.contains(nm) && nm.length > bestLen) {
      best = i + 1;
      bestLen = nm.length;
    }
  }
  return best;
}

class ReaderScreen extends StatefulWidget {
  /// حدود الورد اليومي (داخل مجموعة). في القراءة الحرة تكون ١ إلى ٦٠٤.
  final int from, to;
  final int? initialPage;
  final bool alreadyDone;

  /// null = قراءة حرة بدون مجموعة (ما في زر «أنهيت وردي»).
  final Future<void> Function()? onMarkDone;
  final SharedPreferences prefs;
  const ReaderScreen({
    super.key,
    this.from = 1,
    this.to = 604,
    this.initialPage,
    this.alreadyDone = false,
    this.onMarkDone,
    required this.prefs,
  });

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> with WidgetsBindingObserver {
  late final QuranRepo repo = QuranRepo(widget.prefs);
  late int page = (widget.initialPage ?? widget.from).clamp(widget.from, widget.to);
  late double fontSize = widget.prefs.getDouble('qfont') ?? 26;
  late Future<List<QuranAyah>> future = repo.page(page);
  bool local = false;

  /// وضع التركيز: يبقى حتى ينهي المستخدم ورده أو يوقفه بنفسه.
  bool focus = false;

  /// هل الإشعارات مكتومة فعلاً (عدم الإزعاج)؟
  bool muted = false;

  bool get free => widget.onMarkDone == null;

  late final Recitation rec = Recitation(widget.prefs);
  final Map<int, TapGestureRecognizer> _taps = {};

  TapGestureRecognizer _tapFor(AyahRef r) => _taps.putIfAbsent(
        r.hashCode,
        () => TapGestureRecognizer()..onTap = () => _playAyah(r),
      );

  void _clearTaps() {
    final old = _taps.values.toList();
    _taps.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final t in old) {
        t.dispose();
      }
    });
  }

  Future<void> _playAyah(AyahRef r) async {
    final ok = await rec.playFrom(r);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('تعذّر تشغيل التلاوة. تأكد من الاتصال بالإنترنت.'),
      ));
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.prefs.setInt('lastpage', page);
    repo.hasLocal().then((v) {
      if (mounted) setState(() => local = v);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (focus) FocusMode.disable();
    rec.dispose();
    for (final t in _taps.values) {
      t.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    // رجع من الإعدادات بعد منح الإذن: نكتم الإشعارات الآن.
    if (st == AppLifecycleState.resumed && focus && !muted) {
      FocusMode.enable().then((ok) {
        if (mounted) setState(() => muted = ok);
      });
    }
  }

  Future<void> _startFocus() async {
    if (FocusMode.supported && !await FocusMode.hasAccess()) {
      if (!mounted) return;
      final go = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('وضع التركيز'),
          content: const Text(
              'لكتم الإشعارات أثناء القراءة، اسمح لتطبيق الرفيق الصالح بالوصول إلى «عدم الإزعاج» من الإعدادات، ثم ارجع للتطبيق.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('بدون كتم')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('فتح الإعدادات')),
          ],
        ),
      );
      if (go == true) await FocusMode.openSettings();
    }
    final ok = await FocusMode.enable();
    if (!mounted) return;
    setState(() {
      focus = true;
      muted = ok;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok
          ? 'وضع التركيز مفعّل. الإشعارات مكتومة حتى تنهي وردك.'
          : 'وضع التركيز مفعّل.'),
    ));
  }

  Future<void> _stopFocus() async {
    await FocusMode.disable();
    if (mounted) {
      setState(() {
        focus = false;
        muted = false;
      });
    }
  }

  Future<void> _confirmExit() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('أنت في وضع التركيز'),
        content: const Text('هل تريد إيقاف وضع التركيز والخروج من القراءة؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('أكمل القراءة')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('إيقاف والخروج')),
        ],
      ),
    );
    if (leave == true) {
      await _stopFocus();
      if (mounted) Navigator.of(context).pop();
    }
  }

  void _go(int n) {
    rec.stop();
    _clearTaps();
    widget.prefs.setInt('lastpage', n);
    setState(() {
      page = n;
      future = repo.page(n);
    });
  }

  void _size(double d) {
    final v = (fontSize + d).clamp(18.0, 40.0);
    setState(() => fontSize = v);
    widget.prefs.setDouble('qfont', v);
  }

  Widget _body(List<QuranAyah> ayahs) {
    final textStyle = GoogleFonts.amiriQuran(fontSize: fontSize, height: 2.1, color: _ink);
    final markStyle = TextStyle(fontSize: fontSize * 0.7, color: _accent);

    final children = <Widget>[];
    var spans = <InlineSpan>[];
    final playingNow = rec.current.value;
    rec.queue = [for (final a in ayahs) AyahRef(_surahNumber(a), a.n)];
    final hi = TextStyle(backgroundColor: _band.withOpacity(0.9));

    void flush() {
      if (spans.isEmpty) return;
      children.add(Text.rich(
        TextSpan(children: spans, style: textStyle),
        textAlign: TextAlign.justify,
        textDirection: TextDirection.rtl,
      ));
      spans = <InlineSpan>[];
    }

    for (final a in ayahs) {
      var text = a.text;
      if (a.n == 1) {
        flush();
        final sn = _surahNumber(a);
        // ١) اسم السورة
        children.add(Container(
          margin: const EdgeInsets.only(top: 12, bottom: 4),
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _band,
            border: Border.all(color: _accent.withOpacity(0.5)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            a.surah,
            style: GoogleFonts.amiriQuran(
              fontSize: fontSize * 0.95,
              color: _ink,
              fontWeight: FontWeight.bold,
            ),
          ),
        ));
        // ٢) البسملة تحت اسم السورة (إلا الفاتحة آيتها الأولى هي البسملة، والتوبة بلا بسملة)
        if (sn != 1 && sn != 9) {
          text = _stripBasmala(text);
          children.add(Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              _basmala,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: textStyle,
            ),
          ));
        }
      }
      // ٣) الآيات
      final ref = AyahRef(_surahNumber(a), a.n);
      final on = ref == playingNow;
      spans.add(TextSpan(text: text, recognizer: _tapFor(ref), style: on ? hi : null));
      spans.add(TextSpan(
        text: ' ﴿${arNum(a.n)}﴾ ',
        recognizer: _tapFor(ref),
        style: on ? markStyle.merge(hi) : markStyle,
      ));
    }
    flush();

    final credit = local ? localQuranCredit : 'نص المصحف من alquran.cloud';
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        ...children,
        if (credit.isNotEmpty) ...[
          const SizedBox(height: 16),
          Center(
            child: Text(credit,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: _ink.withOpacity(0.6))),
          ),
        ],
        const SizedBox(height: 6),
        Center(
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => launchUrl(Uri.parse('mailto:$contactEmail?subject=${Uri.encodeComponent('خطأ في نص المصحف - صفحة $page')}')),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text.rich(
                TextSpan(children: [
                  const TextSpan(text: 'إن رأيت أي خطأ إملائي فنرجو التواصل عبر البريد: '),
                  TextSpan(
                    text: contactEmail,
                    style: const TextStyle(decoration: TextDecoration.underline),
                  ),
                ]),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, color: _ink.withOpacity(0.55)),
              ),
            ),
          ),
        ),
      ],
    ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLast = page >= widget.to;
    final isFirst = page <= widget.from;
    final total = widget.to - widget.from + 1;
    final index = page - widget.from + 1;

    final base = Theme.of(context);
    return PopScope(
      canPop: !focus,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: Theme(
      data: base.copyWith(
        scaffoldBackgroundColor: _paper,
        appBarTheme: const AppBarTheme(
          backgroundColor: _paper,
          foregroundColor: _ink,
          surfaceTintColor: Colors.transparent,
        ),
        dividerColor: _accent.withOpacity(0.3),
      ),
      child: Scaffold(
        appBar: AppBar(
          title: Text('صفحة ${arNum(page)}'),
          actions: [
            IconButton(
              tooltip: focus ? 'إيقاف وضع التركيز' : 'وضع التركيز',
              isSelected: focus,
              onPressed: focus ? _stopFocus : _startFocus,
              icon: const Icon(Icons.do_not_disturb_off_outlined),
              selectedIcon: const Icon(Icons.do_not_disturb_on, color: _accent),
            ),
            IconButton(
              tooltip: 'تصغير الخط',
              onPressed: () => _size(-2),
              icon: const Icon(Icons.text_decrease),
            ),
            IconButton(
              tooltip: 'تكبير الخط',
              onPressed: () => _size(2),
              icon: const Icon(Icons.text_increase),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              LinearProgressIndicator(
                value: free ? page / 604 : index / total,
                minHeight: 3,
                color: _accent,
                backgroundColor: _band,
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                child: !focus
                    ? const SizedBox(width: double.infinity)
                    : Container(
                        width: double.infinity,
                        color: _band,
                        padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
                        child: Row(children: [
                          const Icon(Icons.do_not_disturb_on, size: 18, color: _accent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              muted ? 'وضع التركيز · الإشعارات مكتومة' : 'وضع التركيز',
                              style: const TextStyle(color: _ink, fontWeight: FontWeight.w600),
                            ),
                          ),
                          TextButton(
                            onPressed: _stopFocus,
                            style: TextButton.styleFrom(foregroundColor: _accent),
                            child: const Text('إيقاف'),
                          ),
                        ]),
                      ),
              ),
              Expanded(
                child: FutureBuilder<List<QuranAyah>>(
                  future: future,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Center(child: LoadingView(size: 64, message: 'نحمّل الصفحة'));
                    }
                    if (snap.hasError || snap.data == null || snap.data!.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('ما قدرنا نحمّل الصفحة. تأكد من الاتصال بالإنترنت.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: _ink)),
                              const SizedBox(height: 12),
                              FilledButton(
                                style: FilledButton.styleFrom(backgroundColor: _accent),
                                onPressed: () => _go(page),
                                child: const Text('إعادة المحاولة'),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    return TweenAnimationBuilder<double>(
                      key: ValueKey(page),
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                      builder: (_, v, child) => Opacity(
                        opacity: v,
                        child: Transform.translate(offset: Offset(0, 8 * (1 - v)), child: child),
                      ),
                      child: ValueListenableBuilder<AyahRef?>(
                        valueListenable: rec.current,
                        builder: (_, __, ___) => _body(snap.data!),
                      ),
                    );
                  },
                ),
              ),
              ValueListenableBuilder<AyahRef?>(
                valueListenable: rec.current,
                builder: (_, cur, __) => AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  child: cur == null
                      ? Padding(
                          padding: const EdgeInsets.only(top: 4, bottom: 2),
                          child: Text(
                            'اضغط على أي آية لسماعها بصوت ${reciterName(rec.reciter)}',
                            style: TextStyle(color: _ink.withOpacity(0.6), fontSize: 12),
                          ),
                        )
                      : Container(
                          width: double.infinity,
                          color: _band,
                          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                          child: Row(children: [
                            const Icon(Icons.graphic_eq, color: _accent, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${reciterName(rec.reciter)} · الآية ${arNum(cur.n)}',
                                style: const TextStyle(color: _ink, fontWeight: FontWeight.w600),
                              ),
                            ),
                            ValueListenableBuilder<bool>(
                              valueListenable: rec.playing,
                              builder: (_, pl, __) => IconButton(
                                tooltip: pl ? 'إيقاف مؤقت' : 'تشغيل',
                                color: _ink,
                                onPressed: rec.toggle,
                                icon: Icon(pl ? Icons.pause_circle : Icons.play_circle),
                              ),
                            ),
                            IconButton(
                              tooltip: 'إيقاف التلاوة',
                              color: _ink,
                              onPressed: rec.stop,
                              icon: const Icon(Icons.stop_circle_outlined),
                            ),
                          ]),
                        ),
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            foregroundColor: _ink, side: const BorderSide(color: _accent)),
                        onPressed: isFirst ? null : () => _go(page - 1),
                        child: const Text('السابق'),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        free ? '${arNum(page)} / ٦٠٤' : '${arNum(index)} من ${arNum(total)}',
                        style: const TextStyle(color: _ink),
                      ),
                    ),
                    Expanded(
                      child: (isLast && !free)
                          ? FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: _accent),
                              onPressed: () async {
                                if (!widget.alreadyDone) await widget.onMarkDone!();
                                if (focus) await _stopFocus();
                                if (context.mounted) Navigator.of(context).pop();
                              },
                              child: Text(widget.alreadyDone ? 'إغلاق' : 'أنهيت وردي'),
                            )
                          : FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: _accent),
                              onPressed: isLast ? null : () => _go(page + 1),
                              child: const Text('التالي'),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}

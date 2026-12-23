import '../shimmer.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../contact.dart';
import '../data.dart';
import '../focus.dart';
import '../quran_source.dart';
import '../recitation.dart';
import '../surahs.dart';
import '../content.dart';
import '../tafsir.dart';
import '../bookmarks.dart';
import '../i18n.dart';
import 'sign_in_screen.dart';

// ألوان القراءة: ورق بني فاتح هادئ وحبر بني غامق، وفي الوضع الداكن ورق داكن دافئ وحبر فاتح.
bool _readerDark = false;
Color get _paper => _readerDark ? Color(0xFF1C1915) : Color(0xFFF1E4CC);
Color get _ink => _readerDark ? Color(0xFFE9DFCB) : Color(0xFF3E2C1C);
Color get _accent => _readerDark ? Color(0xFFCFA968) : Color(0xFF7A5A32);
Color get _band => _readerDark ? Color(0xFF2B251D) : Color(0xFFE4D2B0);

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
  final Map<AyahRef, String> _texts = {}; // نص الآيات المعروضة (لحفظها)

  TapGestureRecognizer _tapFor(AyahRef r) => _taps.putIfAbsent(
        r.hashCode,
        () => TapGestureRecognizer()..onTap = () => _onAyahTap(r),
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

  /// الضغط على آية: خياران، الاستماع من القارئ أو قراءة التفسير.
  Future<void> _onAyahTap(AyahRef r) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: _paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
              trf('{0} · الآية {1}', [
                trf('سورة {0}', [surahName(r.sn - 1, surahNames[r.sn - 1])]),
                arNum(r.n),
              ]),
              textAlign: TextAlign.center,
              style: GoogleFonts.amiri(fontSize: 20, fontWeight: FontWeight.bold, color: _ink),
            ),
            SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _accent, minimumSize: Size.fromHeight(52)),
              onPressed: () => Navigator.pop(c, 'play'),
              icon: Icon(Icons.play_circle_outline),
              label: Text(trf('استمع للآية بصوت {0}', [tr(reciterName(rec.reciter))])),
            ),
            SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  foregroundColor: _ink, side: BorderSide(color: _accent), minimumSize: Size.fromHeight(52)),
              onPressed: () => Navigator.pop(c, 'tafsir'),
              icon: Icon(Icons.menu_book_outlined),
              label: Text(tr('تفسير الآية')),
            ),
            SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  foregroundColor: _ink, side: BorderSide(color: _accent), minimumSize: Size.fromHeight(52)),
              onPressed: () => Navigator.pop(c, 'save'),
              icon: Icon(findBookmark(widget.prefs, r.sn, r.n) == null ? Icons.bookmark_border : Icons.bookmark),
              label: Text(findBookmark(widget.prefs, r.sn, r.n) == null
                  ? tr('حفظ الآية مع ملاحظة')
                  : tr('الآية محفوظة · تعديل الملاحظة')),
            ),
          ]),
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'play') await _playAyah(r);
    if (choice == 'tafsir') await showTafsir(context, r.sn, r.n);
    if (choice == 'save') {
      final changed = await editBookmark(context, widget.prefs, sn: r.sn, n: r.n, page: page, text: _texts[r] ?? '');
      if (changed && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('تم الحفظ'))));
      }
    }
  }

  Future<void> _playAyah(AyahRef r) async {
    final ok = await rec.playFrom(r);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr('تعذّر تشغيل التلاوة. تأكد من الاتصال بالإنترنت.')),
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
          title: Text(tr('وضع التركيز')),
          content: Text(
              tr('لكتم الإشعارات أثناء القراءة، اسمح لتطبيق الرفيق الصالح بالوصول إلى «عدم الإزعاج» من الإعدادات، ثم ارجع للتطبيق.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('بدون كتم'))),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('فتح الإعدادات'))),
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
          ? tr('وضع التركيز مفعّل. الإشعارات مكتومة حتى تنهي وردك.')
          : tr('وضع التركيز مفعّل.')),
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
        title: Text(tr('أنت في وضع التركيز')),
        content: Text(tr('هل تريد إيقاف وضع التركيز والخروج من القراءة؟')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('أكمل القراءة'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('إيقاف والخروج'))),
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

  /// معاني الصفحة تحتها: التفسير الميسر في الواجهة العربية (مخفي حتى يطلبه)، والترجمة في الإنجليزية (ظاهرة).
  late bool meaning = widget.prefs.getBool('page_meaning') ?? isEn;

  void _toggleMeaning() {
    setState(() => meaning = !meaning);
    widget.prefs.setBool('page_meaning', meaning);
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
          margin: EdgeInsets.only(top: 12, bottom: 4),
          padding: EdgeInsets.symmetric(vertical: 12),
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
            padding: EdgeInsets.symmetric(vertical: 8),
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
      _texts[ref] = text;
      final on = ref == playingNow;
      spans.add(TextSpan(text: text, recognizer: _tapFor(ref), style: on ? hi : null));
      spans.add(TextSpan(
        text: ' ﴿${arNum(a.n)}﴾ ',
        recognizer: _tapFor(ref),
        style: on ? markStyle.merge(hi) : markStyle,
      ));
    }
    flush();

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 760),
        child: ListView(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        ...children,
        SizedBox(height: 16),
        Center(
          child: TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: _accent),
            onPressed: _toggleMeaning,
            icon: Icon(isEn ? Icons.translate : Icons.menu_book_outlined, size: 18),
            label: Text(meaning ? tr('إخفاء تفسير الصفحة') : tr('تفسير الصفحة')),
          ),
        ),
        if (meaning)
          _PageMeaning(
            key: ValueKey(page),
            refs: [for (final a in ayahs) AyahRef(_surahNumber(a), a.n)],
            ink: _ink,
            accent: _accent,
            onTap: (r) => showTafsir(context, r.sn, r.n),
          ),
      ],
    ),
      ),
    );
  }

  /// القراءة تحتاج تسجيل الدخول (حتى يُحفظ التقدّم في الحساب).
  @override
  Widget build(BuildContext context) => SignInGate(
        reason: tr('سجّل دخولك لتقرأ، ويُحفظ وردك وتقدّمك في حسابك.'),
        child: Builder(builder: _build),
      );

  Widget _build(BuildContext context) {
    _readerDark = Theme.of(context).brightness == Brightness.dark;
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
        appBarTheme: AppBarTheme(
          backgroundColor: _paper,
          foregroundColor: _ink,
          surfaceTintColor: Colors.transparent,
        ),
        dividerColor: _accent.withOpacity(0.3),
      ),
      child: Scaffold(
        appBar: AppBar(
          title: Text(trf('صفحة {0}', [arNum(page)])),
          actions: [
            IconButton(
              tooltip: focus ? tr('إيقاف وضع التركيز') : tr('وضع التركيز'),
              isSelected: focus,
              onPressed: focus ? _stopFocus : _startFocus,
              icon: Icon(Icons.do_not_disturb_off_outlined),
              selectedIcon: Icon(Icons.do_not_disturb_on, color: _accent),
            ),
            IconButton(
              tooltip: tr('تصغير الخط'),
              onPressed: () => _size(-2),
              icon: Icon(Icons.text_decrease),
            ),
            IconButton(
              tooltip: tr('تكبير الخط'),
              onPressed: () => _size(2),
              icon: Icon(Icons.text_increase),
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
                duration: Duration(milliseconds: 220),
                curve: Curves.easeOut,
                child: !focus
                    ? SizedBox(width: double.infinity)
                    : Container(
                        width: double.infinity,
                        color: _band,
                        padding: EdgeInsets.fromLTRB(16, 8, 8, 8),
                        child: Row(children: [
                          Icon(Icons.do_not_disturb_on, size: 18, color: _accent),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              muted ? tr('وضع التركيز · الإشعارات مكتومة') : tr('وضع التركيز'),
                              style: TextStyle(color: _ink, fontWeight: FontWeight.w500),
                            ),
                          ),
                          TextButton(
                            onPressed: _stopFocus,
                            style: TextButton.styleFrom(foregroundColor: _accent),
                            child: Text(tr('إيقاف')),
                          ),
                        ]),
                      ),
              ),
              Expanded(
                child: FutureBuilder<List<QuranAyah>>(
                  future: future,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      // وميض أسطر الصفحة بدل مؤشر التحميل
                      return Padding(
                        padding: EdgeInsets.fromLTRB(24, 28, 24, 24),
                        child: SingleChildScrollView(
                          physics: NeverScrollableScrollPhysics(),
                          child: SkeletonLines(lines: 14, height: 18, gap: 22),
                        ),
                      );
                    }
                    if (snap.hasError || snap.data == null || snap.data!.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(tr('ما قدرنا نحمّل الصفحة. تأكد من الاتصال بالإنترنت.'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: _ink)),
                              SizedBox(height: 12),
                              FilledButton(
                                style: FilledButton.styleFrom(backgroundColor: _accent),
                                onPressed: () => _go(page),
                                child: Text(tr('إعادة المحاولة')),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    return TweenAnimationBuilder<double>(
                      key: ValueKey(page),
                      tween: Tween(begin: 0, end: 1),
                      duration: Duration(milliseconds: 300),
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
                  duration: Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  child: cur == null
                      ? Padding(
                          padding: EdgeInsets.only(top: 4, bottom: 2),
                          child: Text(
                            tr('اضغط على أي آية لسماعها أو لقراءة تفسيرها'),
                            style: TextStyle(color: _ink.withOpacity(0.6), fontSize: 12),
                          ),
                        )
                      : Container(
                          width: double.infinity,
                          color: _band,
                          padding: EdgeInsets.fromLTRB(16, 4, 8, 4),
                          child: Row(children: [
                            Icon(Icons.graphic_eq, color: _accent, size: 20),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                trf('{0} · الآية {1}', [tr(reciterName(rec.reciter)), arNum(cur.n)]),
                                style: TextStyle(color: _ink, fontWeight: FontWeight.w500),
                              ),
                            ),
                            ValueListenableBuilder<bool>(
                              valueListenable: rec.playing,
                              builder: (_, pl, __) => IconButton(
                                tooltip: pl ? tr('إيقاف مؤقت') : tr('تشغيل'),
                                color: _ink,
                                onPressed: rec.toggle,
                                icon: Icon(pl ? Icons.pause_circle : Icons.play_circle),
                              ),
                            ),
                            IconButton(
                              tooltip: tr('إيقاف التلاوة'),
                              color: _ink,
                              onPressed: rec.stop,
                              icon: Icon(Icons.stop_circle_outlined),
                            ),
                          ]),
                        ),
                ),
              ),
              Divider(height: 1),
              Padding(
                padding: EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            foregroundColor: _ink, side: BorderSide(color: _accent)),
                        onPressed: isFirst ? null : () => _go(page - 1),
                        child: Text(tr('السابق')),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        free ? trf('{0} / ٦٠٤', [arNum(page)]) : trf('{0} من {1}', [arNum(index), arNum(total)]),
                        style: TextStyle(color: _ink),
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
                              child: Text(widget.alreadyDone ? tr('إغلاق') : tr('أنهيت وردي')),
                            )
                          : FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: _accent),
                              onPressed: isLast ? null : () => _go(page + 1),
                              child: Text(tr('التالي')),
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

/// معاني آيات الصفحة بلغة الواجهة (نص المصدر كما هو). الضغط على الآية يفتحها وحدها مع الحواشي.
class _PageMeaning extends StatefulWidget {
  final List<AyahRef> refs;
  final Color ink, accent;
  final void Function(AyahRef) onTap;
  const _PageMeaning({super.key, required this.refs, required this.ink, required this.accent, required this.onTap});

  @override
  State<_PageMeaning> createState() => _PageMeaningState();
}

class _PageMeaningState extends State<_PageMeaning> {
  final en = isEn;
  late final Future<List<AyahMeaning>> future =
      Future.wait([for (final r in widget.refs) ayahMeaning(r.sn, r.n, en: en)]);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<AyahMeaning>>(
      future: future,
      builder: (_, s) {
        if (s.hasError) {
          return Text(tr('تعذّر التحميل. تأكد من الاتصال بالإنترنت.'),
              textAlign: TextAlign.center, style: TextStyle(color: widget.ink));
        }
        final l = s.data;
        if (l == null) return SkeletonLines(lines: 6);
        return Directionality(
          textDirection: en ? TextDirection.ltr : TextDirection.rtl,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, m) in l.indexed) ...[
              if (i == 0 || widget.refs[i].sn != widget.refs[i - 1].sn)
                Padding(
                  padding: EdgeInsets.fromLTRB(8, 16, 8, 4),
                  child: Text(trf('سورة {0}', [surahName(widget.refs[i].sn - 1, surahNames[widget.refs[i].sn - 1])]),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: widget.accent)),
                ),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => widget.onTap(widget.refs[i]),
                child: Padding(
                  padding: EdgeInsets.all(8),
                  child: Text.rich(TextSpan(
                    style: meaningText(en, widget.ink),
                    children: [
                      TextSpan(
                          text: en ? '${widget.refs[i].n}  ' : '﴿${arNum(widget.refs[i].n)}﴾ ',
                          style: TextStyle(fontWeight: FontWeight.w700, color: widget.accent)),
                      TextSpan(text: m.text),
                    ],
                  )),
                ),
              ),
            ],
            Padding(
              padding: EdgeInsets.fromLTRB(8, 12, 8, 0),
              child: MeaningSource(l.first.version, en: en, color: widget.ink.withOpacity(0.7)),
            ),
          ]),
        );
      },
    );
  }
}

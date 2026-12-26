import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../account_sync.dart';
import '../content.dart';
import '../data.dart';
import '../hadith_search.dart';
import '../i18n.dart';
import '../mic_button.dart';
import '../responsive.dart';
import '../share_card.dart';
import '../shimmer.dart';
import '../tafsir.dart';
import '../widgets.dart';
import 'rafeeq_screen.dart' show RafeeqAvatar;
import 'sign_in_screen.dart';

void openHadith(BuildContext context, List<int> ids, int index, {String title = 'الحديث'}) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => HadithScreen(ids: ids, index: index, title: title)));

/// صفحة «الأحاديث»: خانة رفيق للبحث، ثم حديث اليوم والمواضيع.
class HadithTopicsScreen extends StatefulWidget {
  const HadithTopicsScreen({super.key});

  @override
  State<HadithTopicsScreen> createState() => _HadithTopicsScreenState();
}

class _HadithTopicsScreenState extends State<HadithTopicsScreen> {
  late Future<HadithIndex> index = hadithIndex();
  final input = TextEditingController();
  HadithSearch? engine;
  List<int> found = const [];
  String q = '';
  String? asked; // السؤال الذي بحث عنه رفيق بالمعنى
  bool busy = false;
  String? error;

  static const _icons = {
    12: Icons.menu_book_outlined,
    265: Icons.workspace_premium_outlined,
    266: Icons.handshake_outlined,
    267: Icons.diversity_1_outlined,
    268: Icons.volunteer_activism_outlined,
    269: Icons.favorite_border,
    367: Icons.mosque_outlined,
  };

  @override
  void initState() {
    super.initState();
    _loadEngine();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> _loadEngine() async {
    try {
      final e = await hadithSearch();
      if (!mounted) return;
      setState(() {
        engine = e;
        if (q.isNotEmpty && asked == null) found = e.search(q, typing: true);
      });
    } catch (_) {}
  }

  /// أثناء الكتابة: بحث فوري في نص الأحاديث على الجهاز.
  void _typed(String v) => setState(() {
        q = v.trim();
        asked = error = null;
        found = engine?.search(q, typing: true) ?? const [];
      });

  /// زر الإرسال: رفيق يفهم المعنى ويقترح كلمات، والتطبيق يبحث بها. النص المعروض من المصدر دائماً.
  Future<void> _ask([String? text]) async {
    if (text != null) {
      input.text = text;
      _typed(text);
    }
    if (q.isEmpty || busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (engine == null) await _loadEngine();
    final e = engine;
    if (e == null) return setState(() => error = tr('تعذّر الاتصال. تأكد من الإنترنت وحاول مرة أخرى.'));
    if (!AccountSync.signedIn) {
      if (found.isNotEmpty) return; // نتائج الجهاز تكفي الزائر، والدخول للبحث بالمعنى فقط
      if (!mounted || !await requireSignIn(context, reason: tr('سجّل دخولك ليبحث لك رفيق عن الحديث بمعناه'))) return;
    }
    final question = q;
    setState(() {
      busy = true;
      error = null;
    });
    List<String>? phrases;
    var code = 'network';
    try {
      final res = await Supabase.instance.client.functions.invoke('rafeeq', body: {'find': clip(question, 300)});
      phrases = [for (final x in ((res.data as Map)['phrases'] as List)) '$x'];
    } on FunctionException catch (x) {
      code = x.details is Map ? '${(x.details as Map)['error']}' : 'busy';
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      busy = false;
      if (q != question) return; // غيّر كلامه أثناء البحث
      if (phrases == null) {
        error = switch (code) {
          'network' => tr('تعذّر الاتصال. تأكد من الإنترنت وحاول مرة أخرى.'),
          'limit' => tr('وصلت إلى حد البحث مع رفيق اليوم. البحث أثناء الكتابة يعمل كالمعتاد.'),
          _ => tr('رفيق مشغول الآن. حاول مرة أخرى بعد دقيقة.'),
        };
        return;
      }
      asked = question;
      found = e.searchAll(question, phrases);
    });
  }

  void _clear() {
    input.clear();
    _typed('');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('الأحاديث'))),
      body: FutureBuilder<HadithIndex>(
        future: index,
        builder: (context, s) {
          if (s.hasError) {
            return _LoadError(onRetry: () {
              setState(() => index = hadithIndex());
              _loadEngine();
            });
          }
          final ix = s.data;
          if (ix == null) return const PageColumn(children: [SkeletonLines(lines: 8)]);
          final searching = q.isNotEmpty;
          return _Rows(
            header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _RafeeqSearch(
                input: input,
                busy: busy,
                onChanged: _typed,
                onAsk: _ask,
                onClear: searching ? _clear : null,
              ),
              if (searching) _status(context) else ..._home(context, ix),
            ]),
            count: searching ? found.length : 0,
            row: (i) => _hadithRow(context, ix, found, i),
            footer: _SourceLine(version: ix.version(isEn)),
          );
        },
      ),
    );
  }

  Widget _status(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final n = arNum(found.length);
    final text = error ??
        (busy
            ? tr('رفيق يبحث…')
            : asked != null
                ? (found.isEmpty
                    ? tr('ما وجدته في أحاديث التطبيق. جرّب كلمة أخرى تتذكرها منه.')
                    : trf('الأقرب لما تبحث عنه: {0}', [n]))
                : (found.isEmpty ? tr('لا يوجد بهذه الكلمات. اضغط «ابحث» ليبحث رفيق بالمعنى.') : trf('النتائج: {0}', [n])));
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Semantics(
        liveRegion: true,
        child: Text(text, style: TextStyle(color: error != null ? cs.error : cs.onSurfaceVariant, fontSize: 13)),
      ),
    );
  }

  List<Widget> _home(BuildContext context, HadithIndex ix) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    Widget tile(HadithTopic t) => LiftTile(
          padding: const EdgeInsets.all(16),
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => HadithListScreen(topic: t, index: ix))),
          child: Row(children: [
            Icon(_icons[t.id] ?? Icons.format_quote_rounded, color: cs.primary, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(t.title(isEn),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w500, height: 1.35)),
                Text(trf('{0} حديثاً', [arNum(t.ids.length)]),
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
              ]),
            ),
          ]),
        );
    final l = ix.topics;
    return [
      const SizedBox(height: 20),
      const _TodayHadith(),
      const SizedBox(height: 24),
      Text(tr('المواضيع'), style: tt.titleMedium),
      const SizedBox(height: 12),
      for (var i = 0; i < l.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: tile(l[i])),
              if (i + 1 < l.length) ...[const SizedBox(width: 12), Expanded(child: tile(l[i + 1]))],
            ]),
          ),
        ),
    ];
  }
}

/// خانة رفيق في صفحة الأحاديث: يكتب جزءاً من الحديث أو معناه، أو يتكلم.
class _RafeeqSearch extends StatefulWidget {
  final TextEditingController input;
  final bool busy;
  final ValueChanged<String> onChanged;
  final Future<void> Function([String?]) onAsk;
  final VoidCallback? onClear;
  const _RafeeqSearch(
      {required this.input, required this.busy, required this.onChanged, required this.onAsk, this.onClear});

  @override
  State<_RafeeqSearch> createState() => _RafeeqSearchState();
}

class _RafeeqSearchState extends State<_RafeeqSearch> {
  MicState mic = MicState.idle;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withOpacity(0.55),
        borderRadius: BorderRadius.circular(kRadius),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const RafeeqAvatar(size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Text(tr('أي حديث تبحث عنه؟ اكتب ما تذكره منه، أو معناه'),
                style: TextStyle(fontWeight: FontWeight.w500, height: 1.5, color: cs.onPrimaryContainer)),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: TextField(
              controller: widget.input,
              onChanged: widget.onChanged,
              onSubmitted: (_) => widget.onAsk(),
              textInputAction: TextInputAction.search,
              maxLength: 300,
              decoration: InputDecoration(
                counterText: '',
                hintText: switch (mic) {
                  MicState.listening => tr('أسمعك… تكلّم ثم اضغط إيقاف'),
                  MicState.writing => tr('أكتب كلامك…'),
                  MicState.idle => tr('مثال: لا حسد إلا في اثنتين'),
                },
                filled: true,
                fillColor: cardColor(context),
                suffixIcon: widget.onClear == null
                    ? null
                    : IconButton(tooltip: tr('مسح'), onPressed: widget.onClear, icon: const Icon(Icons.close, size: 20)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: cs.onSurface.withOpacity(0.12)),
                ),
              ),
            ),
          ),
          if (MicButton.supported && AccountSync.signedIn) ...[
            const SizedBox(width: 4),
            MicButton(
              enabled: !widget.busy,
              onText: (t) => widget.onAsk(t),
              onState: (s) => setState(() => mic = s),
            ),
          ],
          const SizedBox(width: 4),
          IconButton.filled(
            tooltip: tr('ابحث'),
            onPressed: widget.busy ? null : () => widget.onAsk(),
            icon: widget.busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.search),
          ),
        ]),
      ]),
    );
  }
}

/// حديث اليوم مختصراً: النص والتخريج، والضغط يفتح شرحه.
class _TodayHadith extends StatefulWidget {
  const _TodayHadith();

  @override
  State<_TodayHadith> createState() => _TodayHadithState();
}

class _TodayHadithState extends State<_TodayHadith> {
  final future = hadithOfDay(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return FutureBuilder<Hadith>(
      future: future,
      builder: (context, s) {
        if (s.hasError) return const SizedBox.shrink();
        final h = s.data;
        return LiftTile(
          onTap: h == null ? null : () => openHadith(context, [h.id], 0, title: 'حديث اليوم'),
          child: h == null
              ? const SkeletonLines(lines: 4)
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(tr('حديث اليوم'), style: TextStyle(color: cs.primary, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  Text(h.text(isEn),
                      textDirection: isEn ? TextDirection.ltr : TextDirection.rtl,
                      style: isEn
                          ? englishText(cs.onSurface)
                          : GoogleFonts.amiri(fontSize: 20, height: 1.9, color: cs.onSurface)),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: Text(h.takhrij(isEn), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                    ),
                    Text(tr('الشرح'), style: TextStyle(color: cs.primary, fontWeight: FontWeight.w500)),
                    Icon(Icons.chevron_right, size: 20, color: cs.primary),
                  ]),
                ]),
        );
      },
    );
  }
}

/// أحاديث موضوع واحد.
class HadithListScreen extends StatelessWidget {
  final HadithTopic topic;
  final HadithIndex index;
  const HadithListScreen({super.key, required this.topic, required this.index});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(topic.title(isEn))),
        body: _Rows(
          count: topic.ids.length,
          row: (i) => _hadithRow(context, index, topic.ids, i),
        ),
      );
}

Widget _hadithRow(BuildContext context, HadithIndex ix, List<int> ids, int i) => _Row(
      leading: StarNumber(arNum(i + 1)),
      title: ix.title(ids[i], isEn),
      lines: 2,
      onTap: () => openHadith(context, ids, i),
    );

/// الحديث كاملاً: النص، الشرح، الفوائد، معاني الكلمات، والمصدر.
class HadithScreen extends StatefulWidget {
  final List<int> ids;
  final int index;
  final String title; // عنوان الصفحة إذا كان حديثاً واحداً
  const HadithScreen({super.key, required this.ids, required this.index, this.title = 'الحديث'});

  @override
  State<HadithScreen> createState() => _HadithScreenState();
}

class _HadithScreenState extends State<HadithScreen> {
  late int i = widget.index;
  late Future<Hadith> future = hadithById(widget.ids[i]);

  void _go(int n) => setState(() {
        i = n;
        future = hadithById(widget.ids[i]);
      });

  @override
  Widget build(BuildContext context) {
    final many = widget.ids.length > 1;
    return FutureBuilder<Hadith>(
      future: future,
      builder: (context, s) {
        final h = s.connectionState == ConnectionState.done ? s.data : null;
        return Scaffold(
          appBar: AppBar(
            title: Text(many ? trf('الحديث {0} من {1}', [arNum(i + 1), arNum(widget.ids.length)]) : tr(widget.title)),
            actions: [
              // الصورة تتسع للحديث القصير فقط
              if (h != null && h.text(false).length <= 420)
                IconButton(
                  tooltip: tr('مشاركة كصورة'),
                  onPressed: () => shareHadith(context, h),
                  icon: const Icon(Icons.share_outlined),
                ),
              const SizedBox(width: 4),
            ],
          ),
          body: s.hasError
              ? _LoadError(onRetry: () => _go(i))
              : h == null
                  ? const PageColumn(children: [SkeletonLines(lines: 10)])
                  : KeyedSubtree(key: ValueKey(h.id), child: PageColumn(children: _content(context, h))),
          bottomNavigationBar: !many
              ? null
              : SafeArea(
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                              onPressed: i == 0 ? null : () => _go(i - 1),
                              child: Text(tr('السابق')),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                              onPressed: i == widget.ids.length - 1 ? null : () => _go(i + 1),
                              child: Text(tr('التالي')),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }

  List<Widget> _content(BuildContext context, Hadith h) {
    final cs = Theme.of(context).colorScheme;
    final en = isEn;
    final benefits = h.benefits(en);
    final body = en ? englishText(cs.onSurface) : TextStyle(fontSize: 16, height: 1.8, color: cs.onSurface);
    Widget title(String t) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(tr(t), style: Theme.of(context).textTheme.titleMedium?.copyWith(color: cs.primary)),
        );
    return [
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SelectableText(h.text(false),
              textDirection: TextDirection.rtl,
              style: GoogleFonts.amiri(fontSize: 22, height: 1.9, color: cs.onSurface)),
          if (en) ...[
            const Divider(height: 32),
            SelectableText(h.text(true), style: body),
          ],
          const SizedBox(height: 16),
          Text('${h.takhrij(en)} · ${h.grade(en)}', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
        ]),
      ),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        title('الشرح'),
        SelectableText(h.explanation(en), style: body),
      ]),
      if (benefits.isNotEmpty)
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          title('من فوائد الحديث'),
          for (final (n, b) in benefits.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                StarNumber(arNum(n + 1), size: 28),
                const SizedBox(width: 12),
                Expanded(child: SelectableText(b, style: body)),
              ]),
            ),
        ]),
      if (!en && h.words.isNotEmpty)
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          title('معاني الكلمات'),
          for (final (w, m) in h.words)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text.rich(TextSpan(style: body, children: [
                TextSpan(text: '$w: ', style: TextStyle(fontWeight: FontWeight.w500, color: cs.primary)),
                TextSpan(text: m),
              ])),
            ),
        ]),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (h.references.isNotEmpty)
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(tr('المراجع'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(h.references,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(fontSize: 13, height: 1.8, color: cs.onSurfaceVariant)),
                ),
              ],
            ),
          ),
        FutureBuilder<HadithIndex>(
          future: hadithIndex(),
          builder: (_, s) => _SourceLine(version: s.data?.version(en) ?? '', url: h.link(en)),
        ),
      ]),
    ];
  }
}

/// المشاركة بالنص العربي دائماً، ومعه التخريج والمصدر.
void shareHadith(BuildContext context, Hadith h) => showShareCard(context,
    title: 'حديث شريف', text: h.text(false), reference: '${h.takhrij(false)} · HadeethEnc.com', quran: false);

/// المصدر ورقم الإصدار (شرط إعادة النشر)، ويفتح صفحة الحديث الأصلية.
class _SourceLine extends StatelessWidget {
  final String version;
  final String? url;
  const _SourceLine({required this.version, this.url});

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          onPressed: () => launchUrl(Uri.parse(url ?? 'https://hadeethenc.com/${isEn ? 'en' : 'ar'}'),
              mode: LaunchMode.externalApplication),
          icon: const Icon(Icons.open_in_new, size: 16),
          label: Text(trf('المصدر: موسوعة الأحاديث HadeethEnc.com {0}', [version]),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w400)),
        ),
      );
}

class _LoadError extends StatelessWidget {
  final VoidCallback onRetry;
  const _LoadError({required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(tr('تعذّر التحميل. تأكد من الاتصال بالإنترنت.'), textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: Text(tr('إعادة المحاولة'))),
        ]),
      );
}

/// قائمة واحدة بخطوط رفيعة، مثل قائمة السور.
class _Rows extends StatelessWidget {
  final int count;
  final Widget Function(int) row;
  final Widget? header, footer;
  const _Rows({required this.count, required this.row, this.header, this.footer});

  @override
  Widget build(BuildContext context) {
    final pad = isWide(context) ? 32.0 : 16.0;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: CustomScrollView(slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(pad, 16, pad, 12),
            sliver: SliverToBoxAdapter(child: header ?? const SizedBox.shrink()),
          ),
          if (count > 0)
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: pad),
              sliver: DecoratedSliver(
                decoration: BoxDecoration(
                  color: cardColor(context),
                  borderRadius: BorderRadius.circular(kRadius),
                  border: hairline(context),
                ),
                sliver: SliverPadding(
                  padding: const EdgeInsets.all(8),
                  sliver: SliverList.builder(itemCount: count, itemBuilder: (_, i) => row(i)),
                ),
              ),
            ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(pad, 12, pad, 32),
            sliver: SliverToBoxAdapter(child: footer ?? const SizedBox.shrink()),
          ),
        ]),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final Widget leading;
  final String title;
  final int lines;
  final VoidCallback onTap;
  const _Row({required this.leading, required this.title, required this.onTap, this.lines = 1});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: cs.onSurface.withOpacity(0.06)))),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Text(title,
                    maxLines: lines,
                    overflow: TextOverflow.ellipsis,
                    style: isEn
                        ? englishText(cs.onSurface)
                        : const TextStyle(fontSize: 16, height: 1.5, fontWeight: FontWeight.w500)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

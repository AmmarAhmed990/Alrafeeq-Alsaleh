import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../content.dart';
import '../data.dart';
import '../i18n.dart';
import '../responsive.dart';
import '../share_card.dart';
import '../shimmer.dart';
import '../tafsir.dart';
import '../widgets.dart';

void openHadith(BuildContext context, List<int> ids, int index) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => HadithScreen(ids: ids, index: index)));

/// صفحة «الأحاديث»: بحث ومواضيع.
class HadithTopicsScreen extends StatefulWidget {
  const HadithTopicsScreen({super.key});

  @override
  State<HadithTopicsScreen> createState() => _HadithTopicsScreenState();
}

class _HadithTopicsScreenState extends State<HadithTopicsScreen> {
  late Future<HadithIndex> index = hadithIndex();
  String q = '';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr('الأحاديث'))),
      body: FutureBuilder<HadithIndex>(
        future: index,
        builder: (context, s) {
          if (s.hasError) return _LoadError(onRetry: () => setState(() => index = hadithIndex()));
          final ix = s.data;
          if (ix == null) return const PageColumn(children: [SkeletonLines(lines: 8)]);
          final found = ix.search(q);
          return _Rows(
            header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                onChanged: (v) => setState(() => q = v),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: tr('ابحث في الأحاديث'),
                  filled: true,
                  fillColor: cardColor(context),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: cs.onSurface.withOpacity(0.16)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                q.trim().isEmpty
                    ? trf('{0} حديثاً مع الشرح', [arNum(ix.count)])
                    : found.isEmpty
                        ? tr('لا توجد نتائج')
                        : trf('النتائج: {0}', [arNum(found.length)]),
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
              ),
            ]),
            count: q.trim().isEmpty ? ix.topics.length : found.length,
            row: (i) {
              if (q.trim().isNotEmpty) return _hadithRow(context, ix, found, i);
              final t = ix.topics[i];
              return _Row(
                leading: StarNumber(arNum(i + 1)),
                title: t.title(isEn),
                lines: 2,
                trailing: arNum(t.ids.length),
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => HadithListScreen(topic: t, index: ix))),
              );
            },
            footer: _SourceLine(version: ix.version(isEn)),
          );
        },
      ),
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
  const HadithScreen({super.key, required this.ids, required this.index, this.title = 'حديث اليوم'});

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
  final String? trailing;
  final int lines;
  final VoidCallback onTap;
  const _Row({required this.leading, required this.title, required this.onTap, this.trailing, this.lines = 1});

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
              if (trailing != null) ...[
                const SizedBox(width: 8),
                Text(trailing!, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../appearance.dart';
import '../data.dart';
import '../responsive.dart';
import '../surahs.dart';
import '../widgets.dart';
import 'reader_screen.dart';
import '../bookmarks.dart';
import '../i18n.dart';

class SurahsScreen extends StatefulWidget {
  final SharedPreferences prefs;
  const SurahsScreen({super.key, required this.prefs});

  @override
  State<SurahsScreen> createState() => _SurahsScreenState();
}

class _SurahsScreenState extends State<SurahsScreen> {
  String q = '';

  void _open(int page) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ReaderScreen(initialPage: page, prefs: widget.prefs),
    ));
  }

  Widget _tools(BuildContext context, int? last) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        onChanged: (v) => setState(() => q = v),
        decoration: InputDecoration(
          prefixIcon: Icon(Icons.search),
          hintText: tr('ابحث عن سورة'),
          filled: true,
          fillColor: cardColor(context),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.16)),
          ),
        ),
      ),
      if (last != null && q.isEmpty) ...[
        SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: () => _open(last),
          icon: Icon(Icons.bookmark),
          label: Text(trf('أكمل من حيث وقفت (صفحة {0})', [arNum(last)])),
          style: FilledButton.styleFrom(minimumSize: Size.fromHeight(52)),
        ),
      ],
      if (q.isEmpty) ...[
        SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            await Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => BookmarksScreen(prefs: widget.prefs, onOpen: _open),
            ));
            if (mounted) setState(() {});
          },
          icon: Icon(Icons.collections_bookmark_outlined),
          label: Text(trf('آياتي المحفوظة ({0})', [arNum(loadBookmarks(widget.prefs).length)])),
          style: OutlinedButton.styleFrom(minimumSize: Size.fromHeight(48)),
        ),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final last = widget.prefs.getInt('lastpage');
    final items = <int>[
      for (var i = 0; i < 114; i++)
        if (q.isEmpty || surahNames[i].contains(q.trim())) i
    ];
    final pad = wide ? 32.0 : 16.0;

    return Scaffold(
      appBar: wide ? null : AppBar(
              title: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.menu_book_outlined),
                const SizedBox(width: 8),
                Text(tr('سور القرآن')),
              ]),
              actions: [LangSwitch(), SizedBox(width: 8), ThemeSwitch(), SizedBox(width: 12)],
            ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: kContentMax),
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(pad, wide ? 32 : 8, pad, 16),
                sliver: SliverToBoxAdapter(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (wide) ...[
                      Text(tr('سور القرآن'),
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      SizedBox(height: 16),
                    ],
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: 560),
                      child: _tools(context, last),
                    ),
                  ]),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(pad, 0, pad, 32),
                sliver: DecoratedSliver(
                  decoration: BoxDecoration(
                    color: cardColor(context),
                    borderRadius: BorderRadius.circular(kRadius),
                    border: hairline(context),
                  ),
                  sliver: SliverPadding(
                    padding: const EdgeInsets.all(8),
                    sliver: SliverGrid(
                      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: wide ? 360 : 600,
                        mainAxisExtent: 64,
                        crossAxisSpacing: 16,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (_, k) => _SurahRow(
                          index: items[k],
                          onTap: () => _open(surahStartPage[items[k]]),
                        ),
                        childCount: items.length,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SurahRow extends StatelessWidget {
  final int index;
  final VoidCallback onTap;
  const _SurahRow({required this.index, required this.onTap});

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
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              StarNumber(arNum(index + 1)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(trf('سورة {0}', [surahName(index, surahNames[index])]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
              ),
              Text(trf('صفحة {0}', [arNum(surahStartPage[index])]),
                  style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
            ]),
          ),
        ),
      ),
    );
  }
}

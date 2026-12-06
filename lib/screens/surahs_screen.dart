import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../appearance.dart';
import '../data.dart';
import '../responsive.dart';
import '../surahs.dart';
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
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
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
              title: Text(tr('سور القرآن')),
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
                              ?.copyWith(fontWeight: FontWeight.bold)),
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
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: wide ? 340 : 600,
                    mainAxisExtent: 76,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (_, k) => _SurahCard(
                      index: items[k],
                      onTap: () => _open(surahStartPage[items[k]]),
                    ),
                    childCount: items.length,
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

class _SurahCard extends StatefulWidget {
  final int index;
  final VoidCallback onTap;
  const _SurahCard({required this.index, required this.onTap});

  @override
  State<_SurahCard> createState() => _SurahCardState();
}

class _SurahCardState extends State<_SurahCard> {
  bool hover = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final i = widget.index;
    return MouseRegion(
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      cursor: SystemMouseCursors.click,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 180),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, hover ? -2 : 0, 0),
        decoration: BoxDecoration(
          color: cardColor(context),
          borderRadius: BorderRadius.circular(16),
          boxShadow: softShadow(hover: hover),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: widget.onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: hover ? cs.primary : cs.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    arNum(i + 1),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: hover ? cs.onPrimary : cs.onPrimaryContainer,
                    ),
                  ),
                ),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(trf('سورة {0}', [surahName(i, surahNames[i])]),
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      Text(trf('صفحة {0}', [arNum(surahStartPage[i])]),
                          style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

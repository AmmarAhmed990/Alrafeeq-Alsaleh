import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../appearance.dart';
import '../data.dart';
import '../responsive.dart';
import '../surahs.dart';
import 'reader_screen.dart';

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
          prefixIcon: const Icon(Icons.search),
          hintText: 'ابحث عن سورة',
          filled: true,
          fillColor: cardColor(context),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      if (last != null && q.isEmpty) ...[
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: () => _open(last),
          icon: const Icon(Icons.bookmark),
          label: Text('أكمل من حيث وقفت (صفحة ${arNum(last)})'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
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
              title: const Text('سور القرآن'),
              actions: const [ThemeSwitch(), SizedBox(width: 12)],
            ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kContentMax),
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(pad, wide ? 32 : 8, pad, 16),
                sliver: SliverToBoxAdapter(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (wide) ...[
                      Text('سور القرآن',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                    ],
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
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
        duration: const Duration(milliseconds: 180),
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
              padding: const EdgeInsets.symmetric(horizontal: 16),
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
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('سورة ${surahNames[i]}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      Text('صفحة ${arNum(surahStartPage[i])}',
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

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data.dart';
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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final last = widget.prefs.getInt('lastpage');
    final items = <int>[
      for (var i = 0; i < 114; i++)
        if (q.isEmpty || surahNames[i].contains(q.trim())) i
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('سور القرآن')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => q = v),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'ابحث عن سورة',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          if (last != null && q.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: FilledButton.tonalIcon(
                onPressed: () => _open(last),
                icon: const Icon(Icons.bookmark),
                label: Text('أكمل من حيث وقفت (صفحة ${arNum(last)})'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              ),
            ),
          Expanded(
            child: ListView.builder(
              itemCount: items.length,
              itemBuilder: (_, k) {
                final i = items[k];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: cs.primaryContainer,
                    foregroundColor: cs.onPrimaryContainer,
                    child: Text(arNum(i + 1), style: const TextStyle(fontSize: 13)),
                  ),
                  title: Text('سورة ${surahNames[i]}'),
                  subtitle: Text('صفحة ${arNum(surahStartPage[i])}'),
                  onTap: () => _open(surahStartPage[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

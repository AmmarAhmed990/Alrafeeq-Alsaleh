import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data.dart';
import '../widgets.dart';
import 'reader_screen.dart';

/// ملف شخصي محلي على الجهاز (بدون تسجيل دخول). تسجيل الدخول بالإيميل أو الجوال يُضاف لاحقاً.
class AccountScreen extends StatefulWidget {
  final SharedPreferences prefs;
  const AccountScreen({super.key, required this.prefs});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  late final nameC = TextEditingController(text: widget.prefs.getString('name') ?? '');
  late double font = widget.prefs.getDouble('qfont') ?? 26;

  @override
  void dispose() {
    nameC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final last = widget.prefs.getInt('lastpage');
    final name = nameC.text.trim();
    return Scaffold(
      appBar: AppBar(title: const Text('حسابي')),
      body: PageColumn(children: [
        Center(
          child: CircleAvatar(
            radius: 36,
            backgroundColor: cs.primary,
            foregroundColor: cs.onPrimary,
            child: Text(name.isEmpty ? '؟' : name.characters.first,
                style: const TextStyle(fontSize: 30)),
          ),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('اسمك', style: tt.titleMedium),
            const SizedBox(height: 12),
            TextField(
              controller: nameC,
              maxLength: 24,
              onChanged: (v) {
                widget.prefs.setString('name', clip(v.trim(), 24));
                setState(() {});
              },
              decoration: const InputDecoration(
                hintText: 'يظهر لأصحابك في القروب',
                border: OutlineInputBorder(),
                counterText: '',
              ),
            ),
          ]),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('حجم خط القرآن', style: tt.titleMedium),
            Slider(
              min: 18,
              max: 40,
              divisions: 11,
              value: font,
              label: arNum(font.round()),
              onChanged: (v) {
                setState(() => font = v);
                widget.prefs.setDouble('qfont', v);
              },
            ),
            Center(
              child: Text('بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
                  style: TextStyle(fontSize: font, fontFamily: 'serif')),
            ),
          ]),
        ),
        if (last != null)
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('آخر قراءة', style: tt.titleMedium),
              const SizedBox(height: 8),
              Text('صفحة ${arNum(last)}'),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ReaderScreen(initialPage: last, prefs: widget.prefs),
                )),
                child: const Text('أكمل القراءة'),
              ),
            ]),
          ),
        const MottoCard(),
      ]),
    );
  }
}

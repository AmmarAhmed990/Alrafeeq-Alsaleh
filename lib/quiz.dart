import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'contact.dart';
import 'data.dart';
import 'i18n.dart';
import 'quiz_data.dart';
import 'responsive.dart';
import 'widgets.dart';

// التقدّم في prefs: quiz_done (معرّفات الأسئلة المجاب عنها)، quiz_right (المجاب عنها صحيحاً).

Set<int> _ids(SharedPreferences p, String k) {
  try {
    return {for (final v in jsonDecode(p.getString(k) ?? '[]') as List) (v as num).toInt()};
  } catch (_) {
    return {};
  }
}

Future<void> _saveIds(SharedPreferences p, String k, Set<int> s) => p.setString(k, jsonEncode(s.toList()));

/// سؤال اليوم: يتغير كل يوم ويدور على كل الأسئلة.
QuizQ quizOfDay() {
  final n = DateTime.now();
  final day = DateTime(n.year, n.month, n.day).difference(DateTime(2024)).inDays;
  return quizQuestions[(day * 13) % quizQuestions.length];
}

/// صفحة «أسئلة دينية»: سؤال اليوم، والأقسام مع التقدّم في كل قسم.
class QuizScreen extends StatefulWidget {
  final SharedPreferences prefs;
  final bool tab; // تبويب في الشريط السفلي: بلا زر رجوع، وبلا شريط علوي في الشاشات العريضة
  const QuizScreen({super.key, required this.prefs, this.tab = false});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  SharedPreferences get p => widget.prefs;

  /// يختار المستخدم عدد الأسئلة (٢٠، ٢٥، ٥٠، ٧٥، ١٠٠ أو الكل)، ثم تبدأ الأسئلة:
  /// غير المجاب عنها أولاً بترتيب عشوائي، ثم المجاب عنها.
  Future<void> _choose(String title, List<QuizQ> list) async {
    final counts = [for (final c in const [20, 25, 50, 75, 100]) if (c < list.length) c];
    final n = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      backgroundColor: cardColor(context),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr(title), style: Theme.of(ctx).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(tr('كم سؤالاً تريد؟'), style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 14),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final c in counts)
              ChoiceChip(
                label: Text(arNum(c), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                selected: false,
                onSelected: (_) => Navigator.of(ctx).pop(c),
              ),
            ChoiceChip(
              label: Text(trf('الكل ({0})', [arNum(list.length)]),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              selected: false,
              onSelected: (_) => Navigator.of(ctx).pop(list.length),
            ),
          ]),
        ]),
      ),
    );
    if (n == null) return;
    final done = _ids(p, 'quiz_done');
    final rnd = Random();
    final fresh = list.where((q) => !done.contains(q.id)).toList()..shuffle(rnd);
    final seen = list.where((q) => done.contains(q.id)).toList()..shuffle(rnd);
    await _play([...fresh, ...seen].take(n).toList(), restart: true);
  }

  Future<void> _play(List<QuizQ> list, {bool restart = false}) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => QuizPlayScreen(prefs: p, questions: list, restart: restart),
    ));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final done = _ids(p, 'quiz_done'), right = _ids(p, 'quiz_right');
    final today = quizOfDay();
    return Scaffold(
      appBar: widget.tab && isWide(context)
          ? null
          : AppBar(
              automaticallyImplyLeading: !widget.tab,
              title: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.quiz_outlined),
                const SizedBox(width: 8),
                Text(tr('أسئلة دينية')),
              ]),
            ),
      body: PageColumn(children: [
        LiftTile(
          onTap: () => _play([today], restart: true),
          child: Row(children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(14)),
              child: Icon(Icons.today_outlined, color: cs.onPrimaryContainer),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('سؤال اليوم'), style: tt.titleMedium),
                const SizedBox(height: 2),
                Text(today.q, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
              ]),
            ),
            const Icon(Icons.chevron_left),
          ]),
        ),
        Text(tr('الأقسام'), style: tt.titleMedium),
        for (final e in [...quizCats.entries, const MapEntry('mixed', 'منوعة')])
          () {
            final list = e.key == 'mixed' ? quizQuestions : quizQuestions.where((q) => q.cat == e.key).toList();
            final n = list.where((q) => done.contains(q.id)).length;
            final r = list.where((q) => right.contains(q.id)).length;
            return LiftTile(
              onTap: () => _choose(e.value, list),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Icon(_catIcon(e.key), color: cs.primary),
                  const SizedBox(width: 10),
                  Expanded(child: Text(tr(e.value), style: tt.titleMedium)),
                  Text(trf('{0} من {1}', [arNum(n), arNum(list.length)]),
                      style: TextStyle(color: cs.onSurfaceVariant)),
                ]),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: list.isEmpty ? 0 : n / list.length,
                    minHeight: 8,
                    backgroundColor: cs.primaryContainer,
                  ),
                ),
                if (n > 0) ...[
                  const SizedBox(height: 6),
                  Text(trf('أجبت صحيحاً عن {0}', [arNum(r)]),
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                ],
              ]),
            );
          }(),
        Text(tr('الأسئلة سهلة وفي المتفق عليه، ولكل سؤال مصدره. إن وجدت خطأً فاضغط «أبلغ عن خطأ».'),
            textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
      ]),
    );
  }
}

IconData _catIcon(String c) => switch (c) {
      'quran' => Icons.menu_book_outlined,
      'seerah' => Icons.mosque_outlined,
      'aqeedah' => Icons.verified_outlined,
      'mixed' => Icons.shuffle,
      _ => Icons.auto_stories_outlined,
    };

/// صفحة الأسئلة: سؤال، اختيارات، تلميح قبل الإجابة، ثم الشرح والمصدر.
class QuizPlayScreen extends StatefulWidget {
  final SharedPreferences prefs;
  final List<QuizQ> questions;
  final bool restart; // يعيد الأسئلة كلها حتى المجاب عنها
  const QuizPlayScreen({super.key, required this.prefs, required this.questions, this.restart = false});

  @override
  State<QuizPlayScreen> createState() => _QuizPlayScreenState();
}

class _QuizPlayScreenState extends State<QuizPlayScreen> {
  late List<QuizQ> queue;
  int i = 0;
  int? picked; // فهرس الاختيار في القائمة المخلوطة
  bool hint = false;
  late List<String> shuffled;

  SharedPreferences get p => widget.prefs;
  QuizQ get q => queue[i];

  @override
  void initState() {
    super.initState();
    final done = _ids(p, 'quiz_done');
    queue = widget.restart
        ? [...widget.questions]
        : [...widget.questions.where((x) => !done.contains(x.id)), ...widget.questions.where((x) => done.contains(x.id))];
    _prepare();
  }

  void _prepare() {
    shuffled = [...q.choices]..shuffle(Random(q.id * 7919 + DateTime.now().day));
    picked = null;
    hint = false;
  }

  Future<void> _answer(int k) async {
    if (picked != null) return;
    setState(() => picked = k);
    final done = _ids(p, 'quiz_done')..add(q.id);
    final right = _ids(p, 'quiz_right');
    if (shuffled[k] == q.choices.first) {
      right.add(q.id);
    } else {
      right.remove(q.id);
    }
    await _saveIds(p, 'quiz_done', done);
    await _saveIds(p, 'quiz_right', right);
  }

  void _next() {
    if (i + 1 >= queue.length) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      i++;
      _prepare();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final answered = picked != null;
    final correct = answered && shuffled[picked!] == q.choices.first;
    return Scaffold(
      appBar: AppBar(
        title: Text(queue.length > 1 ? trf('سؤال {0} من {1}', [arNum(i + 1), arNum(queue.length)]) : tr('سؤال اليوم')),
      ),
      body: PageColumn(children: [
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr(quizCats[q.cat] ?? ''), style: TextStyle(color: cs.secondary, fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(q.q, style: tt.titleLarge?.copyWith(height: 1.6)),
            const SizedBox(height: 16),
            for (var k = 0; k < shuffled.length; k++) ...[
              _choice(k, cs),
              const SizedBox(height: 10),
            ],
            if (!answered)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: hint ? null : () => setState(() => hint = true),
                  icon: const Icon(Icons.lightbulb_outline),
                  label: Text(tr('تلميح')),
                ),
              ),
            if (hint && !answered)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Icon(Icons.lightbulb, color: cs.onSecondaryContainer, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text(q.hint, style: TextStyle(color: cs.onSecondaryContainer))),
                ]),
              ),
          ]),
        ),
        if (answered)
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Icon(correct ? Icons.check_circle : Icons.info_outline, color: correct ? cs.primary : cs.error),
                const SizedBox(width: 8),
                Text(correct ? tr('إجابة صحيحة، بارك الله فيك') : tr('الإجابة الصحيحة: ') + q.choices.first,
                    style: TextStyle(fontWeight: FontWeight.w700, color: correct ? cs.primary : cs.error)),
              ]),
              const SizedBox(height: 10),
              Text(q.explain, style: const TextStyle(height: 1.7)),
              const SizedBox(height: 8),
              Text(trf('المصدر: {0}', [q.source]), style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
              const SizedBox(height: 8),
              Row(children: [
                TextButton.icon(
                  onPressed: () => openContactEmail(subject: 'خطأ في سؤال رقم ${q.id}: ${q.q}'),
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  label: Text(tr('أبلغ عن خطأ')),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: _next,
                  child: Text(i + 1 >= queue.length ? tr('إنهاء') : tr('السؤال التالي')),
                ),
              ]),
            ]),
          ),
      ]),
    );
  }

  Widget _choice(int k, ColorScheme cs) {
    final answered = picked != null;
    final isRight = shuffled[k] == q.choices.first;
    Color? bg, fg, border;
    if (answered && isRight) {
      bg = cs.primaryContainer;
      fg = cs.onPrimaryContainer;
      border = cs.primary;
    } else if (answered && k == picked) {
      bg = cs.errorContainer;
      fg = cs.onErrorContainer;
      border = cs.error;
    }
    return OutlinedButton(
      onPressed: answered ? null : () => _answer(k),
      style: OutlinedButton.styleFrom(
        alignment: AlignmentDirectional.centerStart,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        backgroundColor: bg,
        foregroundColor: fg,
        disabledForegroundColor: fg ?? cs.onSurfaceVariant,
        side: BorderSide(color: border ?? cs.outlineVariant, width: border == null ? 1 : 1.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Row(children: [
        Expanded(child: Text(shuffled[k], style: const TextStyle(fontSize: 16, height: 1.5))),
        if (answered && isRight) Icon(Icons.check, color: cs.primary),
        if (answered && k == picked && !isRight) Icon(Icons.close, color: cs.error),
      ]),
    );
  }
}

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../account_sync.dart';
import '../comfort.dart';
import '../data.dart';
import '../i18n.dart';
import '../rafeeq_agent.dart';
import '../responsive.dart';
import '../seasons.dart';
import '../speech_bridge_stub.dart' if (dart.library.js_interop) '../speech_bridge_web.dart';

/// صورة رفيق داخل دائرة.
class RafeeqAvatar extends StatelessWidget {
  final double size;
  const RafeeqAvatar({super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: tr('رفيق'),
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
        clipBehavior: Clip.antiAlias,
        child: Image.asset('assets/icon/rafeeq.png', fit: BoxFit.cover),
      ),
    );
  }
}

/// الاسم الأول للمستخدم المسجّل (من اسمه في حسابه)، وإلا null.
String? rafeeqFirstName(SharedPreferences p) {
  if (!AccountSync.signedIn) return null;
  final meta = AccountSync.user?.userMetadata;
  final full = (p.getString('greet_name') ?? p.getString('name') ?? meta?['full_name'] ?? meta?['name'] ?? '')
      .toString()
      .trim();
  if (full.isEmpty) return null;
  return full.split(RegExp(r'\s+')).first;
}

/// شريط رفيق المختصر أعلى الرئيسية: ترحيب وتذكير بسطر واحد، والضغط يفتح المحادثة.
class RafeeqBanner extends StatelessWidget {
  final SharedPreferences prefs;
  const RafeeqBanner({super.key, required this.prefs});

  String _greeting() {
    final h = DateTime.now().hour;
    return h >= 4 && h < 12 ? tr('صباح الخير') : tr('مساء الخير');
  }

  /// المسجّل: «مساء الخير عمار». غير المسجّل: «مساء الخير، أنا رفيق».
  String _title() {
    final n = rafeeqFirstName(prefs);
    return n == null ? trf('{0}، أنا رفيق', [_greeting()]) : '${_greeting()} $n';
  }

  /// رسالة اليوم بدون ذكاء اصطناعي: انقطاع عن الورد، ثم مناسبة الغد، ثم ورد اليوم.
  String _message() {
    final agent = RafeeqAgent(prefs);
    if (agent.missedTwoDays) {
      return tr('اشتقنا لك، صفحة واحدة اليوم تعيدك للطريق');
    }
    final t = tomorrowSeasons();
    if (t.isNotEmpty) return tr(t.first.body);
    final w = agent.wird;
    if (w['pages_per_day'] != null && w['done_today'] != true) {
      return tr('وردك اليوم ينتظرك. هل نبدأ؟');
    }
    return tr('كيف أقدر أساعدك اليوم؟');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    void open() => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => RafeeqScreen(prefs: prefs),
        ));
    return Semantics(
      button: true,
      label: tr('تحدث مع رفيق'),
      child: Material(
        color: cs.primaryContainer.withOpacity(0.55),
        borderRadius: BorderRadius.circular(kRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(kRadius),
          onTap: open,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 16, 12),
            child: Row(children: [
              const RafeeqAvatar(size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_title(),
                      style: TextStyle(fontWeight: FontWeight.w500, color: cs.onPrimaryContainer)),
                  Text(_message(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: cs.onPrimaryContainer.withOpacity(0.8))),
                ]),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chat_bubble_outline, size: 20, color: cs.primary),
            ]),
          ),
        ),
      ),
    );
  }
}

/// نص عربي؟ (لتحديد اتجاه الفقاعة)
bool _isArabic(String s) => RegExp(r'[\u0600-\u06FF]').hasMatch(s);

/// في النص العربي نوحّد الأرقام إلى ٠-٩ حتى لا تختلط الأرقام اللاتينية بالعربية فتتداخل الكلمات،
/// ونحذف رموز Markdown البسيطة التي قد يرجعها النموذج.
String _clean(String s) {
  var out = s.replaceAll('**', '').replaceAll('__', '');
  if (_isArabic(out)) {
    const d = '٠١٢٣٤٥٦٧٨٩';
    out = out.replaceAllMapped(RegExp(r'[0-9]'), (m) => d[int.parse(m[0]!)]);
  }
  return out;
}

class _Msg {
  final bool fromUser;
  final String text;
  final List<String> options;
  final bool action; // سطر صغير: «أضفت مهمة…»
  final Future<void> Function()? onOption; // خيار محلي بدون ذكاء اصطناعي
  final Map<String, dynamic>? card; // بطاقة آية وحديث، أو أرقام المساعدة
  _Msg(this.fromUser, this.text, {this.options = const [], this.action = false, this.onOption, this.card});
}

class RafeeqScreen extends StatefulWidget {
  final SharedPreferences prefs;
  const RafeeqScreen({super.key, required this.prefs});

  @override
  State<RafeeqScreen> createState() => _RafeeqScreenState();
}

/// المحادثة تعيش خارج الشاشة: إذا خرج المستخدم بعد أن أعطى رفيق مهمة، يكمل رفيق
/// (الرد وتنفيذ الأدوات) في الخلفية، وتظهر النتيجة عند فتح المحادثة مرة أخرى.
class _Chat {
  final msgs = <_Msg>[];
  final history = <Map<String, dynamic>>[]; // محادثة الخادم بصيغة Claude
  final introShown = <String>[];
  bool busy = false;
  int? remaining;
  String? uid;
}

final _chat = _Chat();

/// المحادثة تُحفظ على الجهاز فقط (لا تُرفع للخادم) وتُمسح مع بداية يوم جديد (الساعة ١٢ ليلاً).
const _chatKey = 'rafeeq_chat';

void _saveChat(SharedPreferences p) {
  try {
    final msgs = _chat.msgs.length > 80 ? _chat.msgs.sublist(_chat.msgs.length - 80) : _chat.msgs;
    final hist = _chat.history.length > 40 ? _chat.history.sublist(_chat.history.length - 40) : _chat.history;
    p.setString(
        _chatKey,
        jsonEncode({
          'day': dateKey(DateTime.now()),
          'uid': _chat.uid,
          'remaining': _chat.remaining,
          'intro': _chat.introShown,
          'history': hist,
          'msgs': [
            for (final m in msgs) {'u': m.fromUser, 't': m.text, 'o': m.options, 'a': m.action, if (m.card != null) 'c': m.card}
          ],
        }));
  } catch (_) {}
}

/// يرجع true إذا استُعيدت محادثة اليوم.
bool _loadChat(SharedPreferences p, String? uid) {
  try {
    final raw = p.getString(_chatKey);
    if (raw == null) return false;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    if (j['day'] != dateKey(DateTime.now()) || j['uid'] != uid) {
      p.remove(_chatKey);
      return false;
    }
    _chat
      ..remaining = (j['remaining'] as num?)?.toInt()
      ..introShown.addAll([for (final x in (j['intro'] as List? ?? const [])) '$x'])
      ..history.addAll([for (final h in (j['history'] as List? ?? const [])) Map<String, dynamic>.from(h as Map)])
      ..msgs.addAll([
        for (final m in (j['msgs'] as List? ?? const []))
          _Msg(m['u'] == true, '${m['t']}',
              options: [for (final o in (m['o'] as List? ?? const [])) '$o'], action: m['a'] == true, card: m['c'] is Map ? Map<String, dynamic>.from(m['c'] as Map) : null)
      ]);
    return _chat.msgs.isNotEmpty;
  } catch (_) {
    return false;
  }
}

/// يزيد مع كل تغيير يحدثه رفيق (رسالة أو مهمة أو تذكير)، فتتحدث الرئيسية حتى لو أُغلقت المحادثة.
final rafeeqTick = ValueNotifier<int>(0);
String? _chatDay;

class _RafeeqScreenState extends State<RafeeqScreen> {
  late final agent = RafeeqAgent(widget.prefs);
  final input = TextEditingController();
  final scroll = ScrollController();
  List<_Msg> get msgs => _chat.msgs;
  List<Map<String, dynamic>> get history => _chat.history;
  List<String> get introShown => _chat.introShown;
  bool get busy => _chat.busy;
  set busy(bool v) => _chat.busy = v;
  int? get remaining => _chat.remaining;
  set remaining(int? v) => _chat.remaining = v;

  @override
  void initState() {
    super.initState();
    rafeeqTick.addListener(_onTick);
    // محادثة جديدة إذا تغيّر الحساب أو بدأ يوم جديد
    final uid = AccountSync.user?.id;
    final day = dateKey(DateTime.now());
    if (_chat.uid != uid || _chatDay != day) {
      _chatDay = day;
      _chat
        ..msgs.clear()
        ..history.clear()
        ..introShown.clear()
        ..busy = false
        ..remaining = null
        ..uid = uid;
      _loadChat(widget.prefs, uid);
    }
    if (msgs.isEmpty) {
      _intro();
    } else {
      _scrollDown();
    }
  }

  void _onTick() {
    if (mounted) super.setState(() {});
  }

  /// يعمل حتى بعد إغلاق الشاشة: يغيّر المحادثة المشتركة ويُعلم أي شاشة مفتوحة.
  @override
  void setState(VoidCallback fn) {
    fn();
    _saveChat(widget.prefs);
    rafeeqTick.value++;
  }

  @override
  void dispose() {
    rafeeqTick.removeListener(_onTick);
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _rafeeq(String text, {List<String> options = const [], Future<void> Function()? onOption}) {
    introShown.add(text);
    msgs.add(_Msg(false, text, options: options, onOption: onOption));
  }

  /// الترحيب: بدون ذكاء اصطناعي، فلا يُحسب من الحد اليومي.
  void _intro() {
    final n = rafeeqFirstName(widget.prefs);
    if (n != null) _rafeeq(trf('أهلاً {0}', [n]));
    _rafeeq(tr(
        'السلام عليكم، أنا رفيق، مساعدك في تطبيق الرفيق الصالح. اسألني عن أي شيء، وعندي مزايا خاصة:\n• إضافة مهامك اليومية وتنظيمها\n• تذكيرك بوردك وتشجيعك إذا انقطعت\n• حساب زكاة مالك بدقة\n• تنبيهك بصيام الاثنين والخميس والأيام البيض وعشر ذي الحجة\n• تعديل أوقات التذكيرات بمجرد أن تكتب لي\n• أسمعك إذا ضاق صدرك، مع آية وحديث وحل إن أردت'));
    if (!AccountSync.signedIn) {
      _rafeeq(tr('للتحدث معي، سجّل دخولك بحساب Google أولاً.'),
          options: [tr('تسجيل الدخول بـ Google')], onOption: () async {
        try {
          await AccountSync.google();
        } catch (_) {}
      });
      return;
    }
    if (agent.missedTwoDays) {
      final n = agent.wird['days_missed_in_a_row'];
      _rafeeq(trf('اشتقنا لك. مضى {0} أيام بدون ورد. لا بأس، صفحة واحدة اليوم تعيدك للطريق، وأحب الأعمال إلى الله أدومها وإن قلّ.',
          [arNum(n as int)]));
    }
    _rafeeq(tr('هل تريد أن أضيف لك المهام اليومية: أذكار الصباح (٧:٠٠)، وأذكار المساء، وسورة الملك؟'),
        options: [tr('نعم، أضفها'), tr('لا، شكراً')], onOption: null);
    for (final e in tomorrowSeasons()) {
      _rafeeq('${tr(e.body)} ${tr('هل تود إضافتها لقائمة مهامك غداً؟')}',
          options: [tr('أضفها لمهام الغد')], onOption: () async {
        await agent.addTask(tr(e.task), due: 'tomorrow');
        _action(trf('أضفت مهمة: {0}', [tr(e.task)]));
      });
    }
  }

  void _action(String text) {
    setState(() => msgs.add(_Msg(false, text, action: true)));
    _scrollDown();
  }

  void _scrollDown() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients) {
        scroll.animateTo(scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _option(_Msg m, String o) async {
    if (busy) return;
    // خيارات الترحيب المحلية
    if (o == tr('نعم، أضفها')) {
      setState(() => msgs.add(_Msg(true, o)));
      await agent.addDailyDefaults();
      _action(tr('أضفت المهام اليومية'));
      setState(() => _rafeeq(tr('تم. هل عندك مهام أخرى تريد إضافتها؟ اكتبها لي.')));
      _scrollDown();
      return;
    }
    if (o == tr('لا، شكراً')) {
      setState(() {
        msgs.add(_Msg(true, o));
        _rafeeq(tr('حاضر. اكتب لي متى ما احتجت شيئاً.'));
      });
      _scrollDown();
      return;
    }
    final f = feelings.where((f) => tr(f.label) == o).firstOrNull;
    if (f != null && m.options.length == feelings.length) {
      setState(() => msgs.add(_Msg(true, o)));
      _showCard(comfortCard(f, agent.nextComfort()));
      setState(() => _rafeeq(tr('الله يشرح صدرك وييسّر أمرك. تبغى نفكر في حل مع بعض؟'),
          options: [_solution(f), tr('يكفيني هذا، شكراً')]));
      _scrollDown();
      return;
    }
    if (o == tr('يكفيني هذا، شكراً')) {
      setState(() {
        msgs.add(_Msg(true, o));
        _rafeeq(tr('أنا موجود متى ما احتجتني.'));
      });
      _scrollDown();
      return;
    }
    if (m.onOption != null) {
      setState(() => msgs.add(_Msg(true, o)));
      await m.onOption!();
      return;
    }
    await _send(o);
  }

  String _solution(Feeling f) => trf('ساعدني بحل: {0}', [tr(f.label)]);

  void _showCard(Map<String, dynamic> c) {
    setState(() => msgs.add(_Msg(false, '', card: c)));
    _scrollDown();
  }

  /// «مهموم؟»: اختيار الشعور يعمل على الجهاز وحده، ولا يُرسل شيء حتى يكتب المستخدم أو يطلب حلاً.
  void _vent() {
    if (busy) return;
    setState(() => _rafeeq(
        tr('أنا معك. اختر الأقرب لما تشعر به، أو اكتب لي براحتك.\nاختيارك يبقى في جهازك. أما ما تكتبه فيُرسل إلى Google لتوليد الرد، فلا تكتب أسماء أو معلومات خاصة.'),
        options: [for (final f in feelings) tr(f.label)]));
    _scrollDown();
  }

  Future<void> _send(String text) async {
    final t = text.trim();
    if (t.isEmpty || busy) return;
    final crisis = soundsLikeCrisis(t);
    if (crisis && !AccountSync.signedIn) {
      input.clear();
      setState(() => msgs.add(_Msg(true, t)));
      _showCard(helpCard);
      return;
    }
    if (!AccountSync.signedIn) {
      setState(() => _rafeeq(tr('للتحدث معي، سجّل دخولك بحساب Google أولاً.')));
      return;
    }
    input.clear();
    setState(() {
      msgs.add(_Msg(true, t));
      if (crisis) msgs.add(_Msg(false, '', card: helpCard));
      busy = true;
    });
    _scrollDown();
    history.add({'role': 'user', 'content': t});

    // حلقة الأدوات: نكرر حتى ينتهي رفيق من الرد (بحد أقصى ٦ خطوات)
    final base = history.length - 1; // موضع رسالة المستخدم
    var retried = false;
    for (var step = 0; step < 6; step++) {
      final r = await agent.send(history, introShown);
      if (r.remaining != null) remaining = r.remaining;
      if (r.error != null) {
        // محاولة ثانية صامتة قبل إظهار أي خطأ
        if (!retried && const ['busy', 'ai_error', 'network'].contains(r.error)) {
          retried = true;
          await Future.delayed(const Duration(milliseconds: 1200));
          step--;
          continue;
        }
        history.removeRange(base, history.length);
        setState(() {
          busy = false;
          _rafeeq(_errorText(r.error!));
        });
        _scrollDown();
        return;
      }
      history.add({
        'role': 'assistant',
        'content': [
          for (final c in r.content)
            if (c['type'] != 'text' || '${c['text']}'.trim().isNotEmpty) c
        ],
      });
      final results = <Map<String, dynamic>>[];
      List<String> options = const [];
      final texts = <String>[];
      for (final c in r.content) {
        if (c['type'] == 'text' && '${c['text']}'.trim().isNotEmpty) {
          texts.add('${c['text']}'.trim());
        } else if (c['type'] == 'tool_use') {
          final args = Map<String, dynamic>.from((c['input'] as Map?) ?? const {});
          if (c['name'] == 'suggest_replies') {
            options = [for (final o in (args['options'] as List? ?? const [])) '$o'];
          }
          if (c['name'] == 'comfort') {
            final f = feelingById('${args['feeling']}');
            final help = args['feeling'] == 'crisis';
            var out = 'error: unknown feeling. Do not quote any verse or hadith from memory.';
            if (help) {
              if (!crisis) _showCard(helpCard);
              out = 'A card with emergency and health hotline numbers is shown. Be caring and brief, ask if they are safe now, and urge them to contact someone they trust now. Do not quote verses or hadith.';
            } else if (f != null) {
              final n = agent.nextComfort();
              _showCard(comfortCard(f, n));
              out = await comfortForModel(f, n);
            }
            results.add({'type': 'tool_result', 'tool_use_id': c['id'], 'content': out});
            continue;
          }
          final (out, shown) = await agent.runTool('${c['name']}', args);
          if (shown != null) _action(shown);
          results.add({'type': 'tool_result', 'tool_use_id': c['id'], 'content': out});
        }
      }
      if (texts.isNotEmpty || options.isNotEmpty) {
        setState(() => msgs.add(_Msg(false, texts.join('\n\n'), options: options)));
        _scrollDown();
      }
      if (r.stopReason == 'tool_use' && results.isNotEmpty) {
        history.add({'role': 'user', 'content': results});
        // suggest_replies وحده: ننتظر اختيار المستخدم
        if (results.length == 1 && options.isNotEmpty && texts.isNotEmpty) {
          history.add({'role': 'assistant', 'content': [
            {'type': 'text', 'text': '…'}
          ]});
          break;
        }
        continue;
      }
      break;
    }
    setState(() => busy = false);
  }

  String _errorText(String e) {
    switch (e) {
      case 'limit':
        return tr('وصلت إلى حدّك اليومي (٣٠ رسالة). أكمل معك غداً إن شاء الله.');
      case 'signin_required':
      case 'unauthorized':
        return tr('للتحدث معي، سجّل دخولك بحساب Google أولاً.');
      case 'no_api_key':
        return tr('رفيق غير جاهز بعد: لم يُضف مفتاح الذكاء الاصطناعي في الخادم.');
      case 'busy':
        return tr('رفيق مشغول الآن. حاول مرة أخرى بعد دقيقة.');
      case 'network':
        return tr('تعذّر الاتصال. تأكد من الإنترنت وحاول مرة أخرى.');
      default:
        return tr('صار خلل بسيط. حاول مرة أخرى بعد قليل.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(children: [
          const RafeeqAvatar(size: 36),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('رفيق')),
            if (remaining != null)
              Text(trf('{0} رسالة متبقية اليوم', [arNum(remaining!)]),
                  style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
          ]),
        ]),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(children: [
              Expanded(
                child: ListView.builder(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  itemCount: msgs.length + (busy ? 1 : 0),
                  itemBuilder: (_, i) {
                    if (i == msgs.length) return _typing(cs);
                    final m = msgs[i];
                    return _bubble(m, cs, last: i == msgs.length - 1);
                  },
                ),
              ),
              if (!busy && !(msgs.isNotEmpty && msgs.last.options.length == feelings.length))
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: TextButton.icon(
                      onPressed: _vent,
                      icon: const Icon(Icons.favorite_border, size: 18),
                      label: Text(tr('مهموم؟ أنا أسمعك')),
                    ),
                  ),
                ),
              _composer(cs),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _typing(ColorScheme cs) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const RafeeqAvatar(size: 28),
            const SizedBox(width: 8),
            Text(tr('رفيق يكتب…'), style: TextStyle(color: cs.onSurfaceVariant)),
          ]),
        ),
      );

  Widget _bubble(_Msg m, ColorScheme cs, {required bool last}) {
    if (m.action) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.check_circle, size: 16, color: cs.primary),
          const SizedBox(width: 8),
          Flexible(child: Text(m.text, style: TextStyle(color: cs.primary, fontSize: 13))),
        ]),
      );
    }
    if (m.card != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Align(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ChatCard(card: m.card!, prefs: widget.prefs),
          ),
        ),
      );
    }
    final mine = m.fromUser;
    final bubble = Container(
      constraints: const BoxConstraints(maxWidth: 560),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: mine ? cs.primary : cardColor(context),
        borderRadius: BorderRadius.circular(16),
        boxShadow: mine ? null : softShadow(),
      ),
      child: SelectableText(
        _clean(m.text),
        textDirection: _isArabic(m.text) ? TextDirection.rtl : TextDirection.ltr,
        style: TextStyle(color: mine ? cs.onPrimary : cs.onSurface, height: 1.7, fontSize: 15),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!mine) ...[const RafeeqAvatar(size: 28), const SizedBox(width: 8)],
              Flexible(child: bubble),
            ],
          ),
          if (m.options.isNotEmpty && last)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 8, start: 36),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final o in m.options)
                  ActionChip(
                    label: Text(o),
                    onPressed: busy ? null : () => _option(m, o),
                  ),
              ]),
            ),
        ],
      ),
    );
  }

  // ---- الكلام بدل الكتابة: يُسجَّل الصوت ويكتبه Gemini نصاً في الخانة، ويراجعه المستخدم قبل الإرسال ----
  bool listening = false, transcribing = false;
  late final bool micOn = recSupported();

  void _snackMsg(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _toggleMic() async {
    if (transcribing) return;
    if (listening) {
      recStop(); // النتيجة تصل عبر recWait في _onAudio
      return;
    }
    final err = await recStart();
    if (!mounted) return;
    if (err.isNotEmpty) {
      _snackMsg(err == 'denied'
          ? tr('اسمح للموقع باستخدام الميكروفون من إعدادات المتصفح.')
          : tr('ما قدرت أسمعك. جرّب مرة ثانية، أو استخدم ميكروفون لوحة المفاتيح.'));
      return;
    }
    setState(() => listening = true);
    _onAudio(await recWait()); // ينتهي بالضغط مرة ثانية أو بعد ٤٥ ثانية
  }

  Future<void> _onAudio(String b64) async {
    if (!mounted) return;
    setState(() {
      listening = false;
      transcribing = b64.isNotEmpty;
    });
    if (b64.isEmpty) {
      _snackMsg(tr('ما قدرت أسمعك. جرّب مرة ثانية، أو استخدم ميكروفون لوحة المفاتيح.'));
      return;
    }
    try {
      final res = await Supabase.instance.client.functions.invoke('rafeeq', body: {
        'audio': {'data': b64, 'mime': 'audio/wav'},
        'lang': appLang.value == 'en' ? 'en' : 'ar',
      });
      final t = ((res.data as Map?)?['text'] ?? '').toString().trim();
      if (t.isEmpty) {
        _snackMsg(tr('ما قدرت أسمعك. جرّب مرة ثانية، أو استخدم ميكروفون لوحة المفاتيح.'));
      } else if (mounted) {
        final before = input.text.trim();
        final text = before.isEmpty ? t : '$before $t';
        input.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
      }
    } catch (_) {
      _snackMsg(tr('ما قدرت أحوّل الصوت الآن. جرّب بعد قليل.'));
    }
    if (mounted) setState(() => transcribing = false);
  }

  Widget _composer(ColorScheme cs) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Row(children: [
        Expanded(
          child: TextField(
            controller: input,
            minLines: 1,
            maxLines: 4,
            maxLength: 1000,
            enabled: !busy,
            textInputAction: TextInputAction.send,
            onSubmitted: _send,
            decoration: InputDecoration(
              hintText: listening
                  ? tr('أسمعك… تكلّم ثم اضغط إيقاف')
                  : transcribing
                      ? tr('أكتب كلامك…')
                      : tr('اكتب لرفيق…'),
              counterText: '',
            ),
          ),
        ),
        if (micOn) ...[
          const SizedBox(width: 8),
          IconButton(
            tooltip: listening ? tr('إيقاف') : tr('تكلّم'),
            onPressed: busy || transcribing ? null : _toggleMic,
            style: listening ? IconButton.styleFrom(backgroundColor: cs.errorContainer) : null,
            icon: transcribing
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(listening ? Icons.stop : Icons.mic_none, color: listening ? cs.onErrorContainer : cs.primary),
          ),
        ],
        const SizedBox(width: 8),
        IconButton.filled(
          tooltip: tr('إرسال'),
          onPressed: busy ? null : () => _send(input.text),
          icon: const Icon(Icons.send),
        ),
      ]),
    );
  }
}

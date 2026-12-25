import 'adhkar.dart';
import 'content.dart' show plainText;
import 'i18n.dart';
import 'surahs.dart';

/// المهام الذكية: يفهم من نص المهمة المكان المقصود داخل التطبيق، فيفتحه الضغط عليها.
/// بلا ذكاء اصطناعي ولا إنترنت. عند الشك يرجع null، فتبقى المهمة عادية.
enum TaskTarget { adhkar, adhkarList, wird, page, hadith, quiz, qibla }

class TaskLink {
  final TaskTarget target;
  final AdhkarCategory? category; // adhkar
  final int page; // page
  const TaskLink(this.target, {this.category, this.page = 0});
}

String _norm(String s) => plainText(s.replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}'))
    .replaceAll(RegExp("['’`]"), '')
    .replaceAll(RegExp(r'[^a-z0-9\u0621-\u064A]+'), ' ')
    .trim();

final _surahs = <String, int>{
  for (var i = 0; i < surahNames.length; i++) _norm(surahNames[i]): i,
  'ياسين': 35,
  'تبارك': 66,
  'الانشراح': 93,
};
final _surahsEn = <String, int>{
  for (var i = 0; i < surahEnNames.length; i++) _norm(surahEnNames[i]): i,
  'yaseen': 35,
  'yasin': 35,
};

/// سور تُعرف باسمها وحده. البقية تحتاج كلمة «سورة» أو فعل قراءة، لأن بعضها أسماء أشخاص وأشياء.
const _alone = {'الفاتحه', 'البقره', 'الكهف', 'يس', 'ياسين', 'السجده', 'الواقعه', 'الملك', 'تبارك'};

final _ayahWords = RegExp(r'(?:^| )[وبل]?(سوره|اقرا|قراءه|تلاوه|حفظ|احفظ) ');
final _readWord = RegExp(r'(?:^| )[وبل]?(اقرا|قراءه|تلاوه|انهي|انهاء|اكمل|اكمال|اتم|اتمام|read|recite|finish) ?');

int? _surahOf(String t) {
  if (_alone.contains(t)) return _surahs[t];
  for (final m in _ayahWords.allMatches(t)) {
    var rest = t.substring(m.end);
    if (rest.startsWith('سوره ')) rest = rest.substring(5);
    for (final e in _surahs.entries) {
      if (rest == e.key || rest.startsWith('${e.key} ')) return e.value;
    }
  }
  final en = RegExp(r'(?:^| )(?:surat|surah|sura) (.+)$').firstMatch(t)?[1];
  if (en != null) {
    for (final e in _surahsEn.entries) {
      final short = e.key.replaceFirst(RegExp(r'^a\w{1,2} '), '');
      for (final n in {e.key, short}) {
        if (en == n || en.startsWith('$n ')) return e.value;
      }
    }
  }
  return null;
}

TaskLink? taskLink(String title, {DateTime? now}) {
  final t = _norm(title);
  if (t.isEmpty) return null;
  bool has(String re) => RegExp(re).hasMatch(t);
  TaskLink adhkar(AdhkarCategory c) => TaskLink(TaskTarget.adhkar, category: c);

  if (has(r'اذكار|adhkar|azkar|athkar')) {
    final am = has(r'صباح|morning'), pm = has(r'مساء|evening');
    if (am && pm) return adhkar((now ?? DateTime.now()).hour < 15 ? morningAdhkar : eveningAdhkar);
    // «أذكار المساء (٧ صباحاً)»: الكلمة الأقرب إلى «أذكار» هي المقصودة
    if (am) return adhkar(morningAdhkar);
    if (pm) return adhkar(eveningAdhkar);
    if (has(r'نوم|sleep|bed')) return adhkar(sleepAdhkar);
    if (has(r'اذان|adhan')) return adhkar(adhanDuas);
    if (has(r'صلاه|prayer')) return adhkar(afterPrayer);
    if (has(r'سفر|travel')) return adhkar(travelDua);
    return const TaskLink(TaskTarget.adhkarList);
  }
  if (has(r'(^| )(ال)?رقيه( |$)|ruqya')) return adhkar(ruqya);
  if (has(r'دعاء (ال)?سفر|travel dua')) return adhkar(travelDua);
  if (has(r'ادعيه نبويه|prophetic dua')) return adhkar(propheticDuas);

  final s = _surahOf(t);
  if (s != null) return TaskLink(TaskTarget.page, page: surahStartPage[s]);

  final quran = has(r'(^| )[وبل]?(ال|لل)?(قران|مصحف)( |$)|quran');
  final pageNo = int.tryParse(RegExp(r'(?:صفحه|page) (\d+)').firstMatch(t)?[1] ?? '');
  if (quran && pageNo != null && pageNo >= 1 && pageNo <= 604) return TaskLink(TaskTarget.page, page: pageNo);

  // «ورد» وحدها قد تعني الزهور، فلا بد من قرينة
  final wird = has(r'(^| )[وبل]?(وردي|وردك|ختمتي)( |$)|(^| )wird( |$)') ||
      has(r'^(ال)?ورده?$') ||
      has(r'(^| )(ال)?ورده? (ال)?(يوم|يومي|قران)( |$)') ||
      (_readWord.hasMatch(t) && has(r'(^| )(ال)?ورد( |$)'));
  if (wird || (quran && (_readWord.hasMatch('$t ') || has(r'^(ال)?قران$')))) return const TaskLink(TaskTarget.wird);

  if (has(r'حديث اليوم|hadith of the day') || (_readWord.hasMatch(t) && has(r'(^| )(ال)?(حديث|احاديث)( |$)|hadith'))) {
    return const TaskLink(TaskTarget.hadith);
  }
  if (has(r'سؤال اليوم|اسئله دينيه|islamic quiz')) return const TaskLink(TaskTarget.quiz);
  if (has(r'^(ال)?قبله$|اتجاه القبله|تحديد القبله|qibla')) return const TaskLink(TaskTarget.qibla);
  return null;
}

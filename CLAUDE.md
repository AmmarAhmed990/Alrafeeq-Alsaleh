# CLAUDE.md — الرفيق الصالح

> «أحب الأعمال إلى الله أدومها وإن قلّ»

## الفكرة

تطبيق ختمة قرآن جماعية:

- المضيف ينشئ مجموعة ويحدد عدد الصفحات اليومية، مثلاً ٤ صفحات.
- الأعضاء ينضمون برمز أو رابط، ويقرؤون ورد اليوم داخل التطبيق، ثم يضغطون «أنهيت وردي» فتظهر علامة صح بجانب أسمائهم.
- من تأخر يمكن تذكيره بزر «ذكّره».

ويخدم التطبيق القارئ الفردي أيضاً:

- قراءة السور مع التلاوة.
- ورد شخصي ومهام وتذكيرات.
- أذكار بمصادرها.
- مساعد ذكي اسمه «رفيق».

التطبيق مجاني، والهدف الاستمرار على القليل.

## التقنيات

- **Flutter (Dart)** بـ Material 3، والواجهة RTL، وفيه تبديل عربي/إنجليزي وفاتح/داكن (الفاتح هو الافتراضي). المنصات: ويب وأندرويد. iOS لم يُبدأ.
- **Supabase** هو الخلفية الوحيدة. لا Firebase إطلاقاً، فلا تضفه.
  - المصادقة: anonymous auth، ثم ربط حساب Google بـ `linkIdentity` / `signInWithOAuth`. رابط العودة: `alrafeeq://login-callback`.
  - Postgres مع RLS. الجداول في `schema.sql`.
  - Edge Function اسمها `rafeeq` (Deno) للمساعد.
- **الحزم:**
  - `supabase_flutter`، `shared_preferences`، `url_launcher`، `http`.
  - `google_fonts`: لـ TextStyles فقط. خط Tajawal مضمَّن عبر `tools/patch_pubspec.py`.
  - `timezone` و`flutter_local_notifications:^19.0.0`.
  - `audioplayers:^6.0.0`، `hijri` (تقويم أم القرى)، `app_links`.
  - `adhan:2.0.0+1` (مواقيت الصلاة)، `geolocator:^14.0.0` (الموقع، اختياري)، `flutter_compass:^0.8.1` (بوصلة القبلة، أندرويد فقط).
- **مصادر المحتوى:**
  - نص المصحف من alquran.cloud، ويُحفظ على الجهاز بعد أول قراءة. `assets/quran/pages.json` فارغ (`{}`) حالياً.
  - التلاوة بصوت علي جابر من quran.com: QDC reciter 158، مع توقيت كل آية.
  - الأذكار من حصن المسلم مع أرقام الأحاديث.
- **الذكاء الاصطناعي:** دالة `rafeeq` تستخدم Gemini إذا وُجد `GEMINI_API_KEY`، وإلا Claude عبر `ANTHROPIC_API_KEY`. المفاتيح في Supabase Edge Function secrets فقط، ولا تُكتب في الكود ولا في المحادثة.
- **CI:** GitHub Actions.
  - `build-apk.yml` يبني APK وينشره في release باسم `latest`.
  - `cloudflare.yml` يبني نسخة الويب وينشرها على Cloudflare Pages (`alrafeeq-alsaleh.pages.dev`) مع `web_static/*.html` عند كل push إلى main. يحتاج secrets: `CLOUDFLARE_API_TOKEN` و`CLOUDFLARE_ACCOUNT_ID`.
  - `netlify.yml` صار يدوياً فقط (نفد رصيد Netlify المجاني في ديسمبر ٢٠٢٦).
  - `pages.yml` (GitHub Pages) صار يدوياً فقط، لأن المستودع خاص والخطة مجانية.

## هيكل الملفات

لا يوجد `pubspec.yaml` ولا مجلدا `android/` و`web/` في المستودع. الـ CI يشغّل `flutter create` ثم `flutter pub add` ثم ينسخ `lib/` و`assets/`، ويطبّق `tools/patch_*.py`. أي حزمة جديدة تُضاف في سطر `flutter pub add` في **كل** ملفات workflow الثلاثة.

```
lib/
  main.dart            التشغيل، Supabase.initialize، الثيم، Root
  config.dart          supabaseUrl، المفتاح المنشور، webUrl، contactEmail
  data.dart            أدوات التاريخ، Plan/planFor (حساب ورد اليوم)
  i18n.dart            tr() / trf('{0}', [..]) / trSource() / surahName() + خريطة _en
  appearance.dart      ThemeSwitch، LangSwitch، ThemeSwitchRow
  account_sync.dart    AccountSync: الدخول بـ Google، push/pull لجدول profiles، حذف الحساب
  notifier.dart        Notifier + NKey/NId: تذكيرات الورد والملك والصباح والمساء والسنن
  seasons.dart         SeasonEvent: الاثنين والخميس، الأيام البيض، عشر ذي الحجة (هجري)
  focus.dart           FocusMode: عدم الإزعاج في أندرويد أثناء القراءة
  recitation.dart      Recitation: تشغيل التلاوة من الآية المضغوطة
  quran_source.dart    QuranRepo / QuranAyah: نص الصفحات
  surahs.dart          أسماء السور وصفحة بداية كل سورة
  adhkar.dart          AdhkarCategory / Dhikr مع المصادر
  progress.dart        سجل القراءة pages_log، خريطة الأيام، ملخص الجمعة، آية اليوم
  ayat_data.dart       آيات «آية اليوم» (نص عثماني من alquran.cloud)
  prayer.dart          مواقيت الصلاة (حزمة adhan، أم القرى)، اختيار المدينة أو الموقع (يبقى على الجهاز)، بطاقة الرئيسية
  qibla.dart           QiblaScreen: اتجاه القبلة من موقع المواقيت، بوصلة حية في أندرويد وزاوية ثابتة في الويب
  hadith_data.dart     أحاديث «حديث اليوم» مع الكتاب والرقم والحكم
  bookmarks.dart       الآيات المحفوظة مع ملاحظة (prefs 'bookmarks')، وصفحة «آياتي المحفوظة»
  my_groups.dart       مجموعات المستخدم المتعددة (prefs 'groups' + اكتشافها من الخادم)، وشريط التبديل بينها
  tafsir.dart          تفسير الآية بالعربية فقط من مصدر واحد: التفسير الميسر (مجمع الملك فهد)، api.quran.com tafsir 16
  rafeeq_agent.dart    RafeeqAgent: سياق المستخدم، تنفيذ الأدوات، الاتصال بالدالة
  contact.dart         فتح Gmail للتواصل
  responsive.dart      نقاط القطع للويب
  widgets.dart         PageColumn، Panel، LiftTile، SoftCard، MottoCard، BootSplash…
  screens/             home_shell (التنقل بأربع تبويبات)، home، group، surahs، reader،
                       adhkar، account، rafeeq، landing
supabase/functions/rafeeq/index.ts   دالة المساعد (Deno)
schema.sql                           الجداول وسياسات RLS والدوال
tools/patch_android.py               تعديلات AndroidManifest وGradle
tools/patch_pubspec.py               الأصول والخطوط في pubspec
tools/patch_signing.py               توقيع APK الإصدار بمفتاح ثابت
tools/patch_web.py                   web/index.html: العنوان والوصف وشاشة تحميل HTML فورية وتحميل مسبق لـ main.dart.js وCanvasKit (الويب يُبنى بـ --no-web-resources-cdn)
web_static/_headers                  تخزين الملفات الثابتة في المتصفح (Cloudflare Pages)
web_static/                          privacy.html، terms.html
assets/icon, assets/loading, assets/quran
setup.ps1                            بناء محلي على ويندوز
```

## قرارات التصميم

- **Supabase وحده للخلفية.** المستخدم يبدأ مجهول الهوية بلا تسجيل، وتسجيل الدخول بـ Google اختياري للمزامنة واستعادة الحساب، وهو شرط لاستخدام رفيق. إذا ظهر الخطأ «Identity is already linked» يرجع التطبيق إلى `signInWithOAuth` عبر `_fallbackIfAlreadyLinked` وعلامة `google_known`.
- **البيانات الشخصية محلية أولاً.** الورد والمهام والإعدادات تُحفظ في `SharedPreferences`، ثم تُرفع صفاً واحداً في `profiles.data` (jsonb) عند الدخول.
- **بيانات المجموعة.** الجداول: `groups` و`members` و`requests` و`allowed` و`completions` و`nudges`، وحذف المجموعة يحذف سجلاتها كلها (on delete cascade). الصلاحيات عبر الدوال `is_host` و`is_member` و`is_allowed` (security definer).
- **رفيق:**
  - العميل يرسل دائماً رسائل بصيغة Claude، والخادم يحوّلها لصيغة Gemini ويحفظ الأجزاء الخام في `gemini_parts`.
  - ترتيب النماذج: `gemini-flash-lite-latest` أولاً، ثم `gemini-flash-latest`. يعمل بـ `thinkingLevel: "low"`، ويعيد المحاولة بدونه إذا رجع خطأ 400.
  - يعيد المحاولة عند 429/500/503، ويُرجع للمستخدم الرسائل التي فشلت.
  - الحد ٣٠ رسالة يومياً (`LIMIT`) و١٥٠ استدعاءً للنموذج (`CALL_LIMIT`)، والعدّ ذرّي عبر `take_ai_quota`/`refund_ai_quota` في جدول `ai_usage` (بلا سياسات RLS، للخادم فقط). أي طلب لا ينتهي برسالة مستخدم يُرفض.
  - الأدوات تُنفَّذ على الجهاز: `add_task`، `set_reminder`، `calculate_zakat` (المستخدم يختار نصاب الذهب أو الفضة)، `suggest_replies`.
  - التطبيق لا يذكر للمستخدم أنه ذكاء اصطناعي.
- **القارئ:** اسم السورة، ثم البسملة، ثم الآيات. خلفية سيبيا تصير داكنة في الوضع الداكن. الضغط على آية يعرض: الاستماع من القارئ، أو تفسير الآية، أو حفظها مع ملاحظة.
- **النصوص:** كل نص عربي جديد في الواجهة يحتاج مدخلاً في `_en` داخل `i18n.dart`.
- **التبرع:** رابط خارجي إلى ehsan.sa فقط، ولا يُجمع أي مال داخل التطبيق.
- **Git:**
  - الرفع بـ `git -c push.negotiate=true push origin HEAD:main`.
  - لا تُضف سطور `Co-Authored-By` أو أي إشارة للذكاء الاصطناعي في الـ commits.
  - المستودع خاص. تنزيل الـ APK من الـ release يحتاج تسجيل الدخول في GitHub.
  - بعد كل تعديل: ادمج في main ليُنشر، ثم أرسل للمستخدم رابط الموقع (`alrafeeq-alsaleh.pages.dev`) فقط. الـ APK يبقى في GitHub release `latest` ولا يُرسل.

## ما خلصناه

- التنقل بأربع تبويبات (الرئيسية، المجموعة، السور، حسابي)، وتصميم متجاوب للويب مع بطاقات ترتفع عند المرور.
- المجموعات: الإنشاء، والانضمام بطلب يوافق عليه المضيف، وتحكم المضيف، و«أنهيت وردي»، و«ذكّره»، والدعوة بواتساب.
- الورد الشخصي والمهام والتقدم، والتذكيرات المحلية (الورد، الملك، أذكار الصباح والمساء، السنن والمواسم).
- القارئ مع تلاوة علي جابر، ووضع التركيز مع عدم الإزعاج في أندرويد.
- الأذكار: الصباح، المساء، النوم، السفر، الأدعية النبوية، مع المصادر وعدّاد ضغط.
- تبديل العربي/الإنجليزي والفاتح/الداكن.
- زر التبرع (ehsan.sa)، وصفحتا الخصوصية والشروط، والتواصل عبر Gmail.
- الدخول بـ Google فقط، والمزامنة، وحذف الحساب من داخل التطبيق.
- رفيق: محادثة عامة، ومهام ذكية، وتشجيع بعد يومين من الانقطاع، وحاسبة زكاة، وتنبيهات السنن، وتعديل التذكيرات بالكلام.
- قسم «المصادر» في حسابي قابل للطي. الاقتباس يظهر في الرئيسية فقط.
- PRD لنسخة الويب مع مخططات حالات الاستخدام والأصناف، في Claude Docs.
- إزالة كل أثر لـ Firebase من الكود.
- ألوان دافئة (عاجي للفاتح، رمادي داكن دافئ للداكن)، وبطاقات ناعمة بزاوية `kRadius`.
- بطاقة الرئيسية حسب الوقت (`TimeCard`): الصباح، المساء، النوم والوتر، والكهف من مغرب الخميس إلى مغرب الجمعة.
- رفيق صار شريطاً مختصراً أعلى الرئيسية (`RafeeqBanner`) بدل الزر العائم.
- عدّاد الأذكار حلقة تمتلئ مع كل ضغطة.
- تذكير الوتر، ومنبه الحوقلة (كل ١/٣/٦/١٢/٢٤ ساعة، بدون ساعات النوم).
- زر «ما هي الختمة الجماعية؟» في المجموعة، وحذف الاقتباس منها.
- جولة تعريفية أول مرة (٣ شاشات، تخطٍّ، تُعاد من حسابي، ولا تظهر لمن جاء برابط دعوة).
- رفيق لا يذكر حديثاً بلا مصدر (الكتاب والرقم والحكم).
- مواقيت الصلاة في الرئيسية مع تذكير قبل الأذان بعشر دقائق، وتذكير وأدعية بين الأذان والإقامة (قسم أذكار `adhan`). التذكيرات لسبعة أيام وتتجدد عند فتح التطبيق، ولا تنبيهات في الويب.
- أكثر من مجموعة للمستخدم الواحد (إنشاء وانضمام)، مع شريط تبديل أعلى تبويب المجموعة.
- المجموعة خاصة (بموافقة المضيف، الافتراضي) أو عامة (`groups.is_public`: من معه الرابط ينضم مباشرة)، تُختار عند الإنشاء وتُغيَّر من إعدادات المضيف.
- حفظ الآيات مع ملاحظة (من قائمة الضغط على الآية)، وصفحة «آياتي المحفوظة» في السور.
- «سلسلة المجموعة»، وخريطة الأيام، و«آية اليوم» مع التفسير الميسر والمشاركة، و«يوم صعب» (صفحة واحدة)، وملخص الأسبوع يوم الجمعة.
- إصلاحات الفحص الأمني (ديسمبر ٢٠٢٦):
  - عدّ رسائل رفيق ذرّي ولا يُتجاوز بـ tool_result مزيف.
  - `members_update` لا يسمح بنقل العضوية لمجموعة أخرى (تعديل الاسم فقط).
  - التحديثات المباشرة عبر قنوات Broadcast خاصة `group:<code>` بدل postgres_changes.
  - الدخول يقبل رجوع `code` فقط (لا `access_token` في الرابط)، ولا تُنقل بيانات الجهاز لحساب لم يبدأ المستخدم الدخول إليه.
  - في CI: توكن Netlify في خطوات النشر فقط، وصلاحية الكتابة لمهمة الإصدار فقط، و`supabase_flutter:2.18.3` مثبت، ومفتاح توقيع APK ثابت من الأسرار (`ANDROID_KEYSTORE_BASE64`، `ANDROID_KEYSTORE_PASSWORD`، `ANDROID_KEY_ALIAS`) إن وُجدت.
- أذكار بعد الصلاة، والرقية الشرعية بمصادرها، و«حديث اليوم» في الرئيسية، واتجاه القبلة (زر البوصلة في بطاقة المواقيت).
- بناء APK: إذا كان سر `ANDROID_KEYSTORE_BASE64` غير صالح يُبنى بتوقيع debug مع تحذير.

## الباقي

- [ ] **iOS:**
  - البناء عبر GitHub Actions (`macos-latest`) أو Codemagic، ثم الرفع إلى TestFlight.
  - إضافة **Sign in with Apple**، لأن البند 4.8 في إرشادات App Store يطلبه.
  - إخفاء وضع التركيز في iOS.
  - في `Info.plist`: مخطط الرابط `alrafeeq://`، وإذن الإشعارات، وتشغيل الصوت في الخلفية.
- [ ] التأكد من وجود `GEMINI_API_KEY` في secrets الخاصة بـ Supabase.
- [ ] قرار حد رفيق: يبقى ٣٠ رسالة يومياً، أم يُرفع عند تفعيل الفوترة؟ (سؤال مفتوح في الـ PRD.)
- [ ] تعبئة `assets/quran/pages.json` لقراءة المصحف بدون إنترنت (اختياري)، وتعبئة `localQuranCredit` معه.
- [ ] مراجعة أرقام صفحات بداية السور في `surahs.dart` مع المصحف المطبوع.
- [ ] في Google Cloud: حذف مفاتيح «auto created by Firebase» فقط. لا تحذف OAuth client الخاص بالدخول بـ Google، ولا مفتاح Gemini.

<div dir="rtl">

# الرفيق الصالح

> «أحب الأعمال إلى الله أدومها وإن قلّ»

منصة إسلامية **مجانية بالكامل**، تعمل موقعاً وتطبيق أندرويد، وتجمع في مكان واحد: الختمة الجماعية، والورد اليومي، والأذكار بمصادرها، ومواقيت الصلاة، والأسئلة الدينية، ومساعداً ذكياً اسمه «رفيق».

- **الموقع:** https://alrafeeq-alsaleh.pages.dev
- **تطبيق أندرويد:** ملف APK في [Releases ← latest](../../releases/tag/latest). المستودع خاص، فالتنزيل يحتاج تسجيل الدخول في GitHub.

---

## الميزات

### الختمة الجماعية (قلب التطبيق)
- المضيف ينشئ مجموعة ويحدد عدد الصفحات اليومية، ويحسب التطبيق ورد كل يوم تلقائياً.
- الانضمام برابط أو رمز. المجموعة **خاصة** (بموافقة المضيف) أو **عامة** (من معه الرابط ينضم مباشرة).
- «أنهيت وردي» تظهر علامة ✓ لكل عضو، وزر «ذكّره» لمن تأخر، والتحديث مباشر بين الأعضاء.
- سلسلة أيام المجموعة، ودعوة الأعضاء بواتساب، وأكثر من مجموعة للمستخدم الواحد.

### القرآن الكريم
- قراءة السور بالرسم العثماني، مع **تلاوة الشيخ علي جابر** من الآية التي تضغطها.
- الضغط على أي آية: استماع، أو **التفسير الميسر**، أو حفظها مع ملاحظة.
- ورد شخصي يومي، و«يوم صعب» (صفحة واحدة)، ووضع تركيز يفعّل «عدم الإزعاج» في أندرويد.
- تكبير خط المصحف حسب رغبة القارئ.

### الصفحة الرئيسية
- وردك اليوم، مع حالة مجموعتك وزر «أنهيت وردي».
- «يومي وأهدافي»: المهام، وأقرب موعد من التقويم.
- بطاقة الوقت (أذكار الصباح أو المساء أو النوم، والكهف يوم الجمعة).
- **مواقيت الصلاة** (تقويم أم القرى) مع تاريخ اليوم الميلادي والهجري، والقبلة، والتذكير قبل الأذان بعشر دقائق.
- **آية اليوم** وتحتها التفسير الميسر، أو **حديث اليوم** وتحته معناه، بالتناوب. وتُشارك **كصورة مصممة** بثلاث خلفيات.
- خريطة الاستمرار (الأيام التي قرأت فيها خلال السنة).

### الأسئلة الدينية
- ٢٨٠ سؤالاً سهلاً ومتوسطاً في سبعة أقسام: القرآن، والسيرة، والأركان والعقيدة، والأذكار والآداب، والصحابة، والأنبياء والرسل، ومنوعة.
- زر **تلميح** يدلّك أين تبحث، ثم **شرح ومصدر** بعد كل إجابة، ورنّة خفيفة عند الإجابة الصحيحة، وزر «أبلغ عن خطأ».
- المحتوى في المتفق عليه فقط، بلا مسائل فقهية خلافية، ولكل سؤال مصدره.

### الأذكار والأدعية
- الصباح، والمساء، وبعد الصلاة، والنوم، وبين الأذان والإقامة، والرقية الشرعية، والسفر، والأدعية النبوية.
- كل ذكر بمصدره (الكتاب ورقم الحديث)، وعدّاد على شكل حلقة تمتلئ.

### التنظيم الشخصي
- **التقويم:** شهر ميلادي مع اليوم الهجري. تضيف فيه مهمة أو اختباراً أو موعداً مع تذكير، وتظهر فيه المواسم تلقائياً (الأيام البيض، ورمضان، وعرفة، والعيدان، وعاشوراء).
- **أهدافي:** هدف الختمات للسنة يُحسب تقدّمه تلقائياً، وأي أهداف أخرى بعدد اختياري وأهداف شهرية.
- **التذكيرات** (أندرويد): الورد، وسورة الملك، والأذكار، والوتر، ومنبه الحوقلة، والسنن والمواسم، والصلاة.

### رفيق (المساعد الذكي)
- إجابات عامة، ولا يذكر حديثاً إلا بمصدره ودرجته.
- يضيف مهاماً، ويضبط التذكيرات بالكلام، ويحسب الزكاة.
- حدّ يومي للرسائل، ويحتاج تسجيل الدخول.

### عام
- عربي (الافتراضي) وإنجليزي، وفاتح وداكن.
- تبدأ بلا تسجيل، والدخول بـ Google اختياري للمزامنة بين الأجهزة، مع حذف الحساب من داخل التطبيق.
- تبرّع عبر منصة إحسان (رابط خارجي فقط، ولا يُجمع أي مال داخل التطبيق).

---

## التقنيات

| الجزء | التقنية |
|---|---|
| التطبيق (ويب وأندرويد) | **Flutter / Dart**، بتصميم Material 3 واتجاه RTL |
| الخادم وقاعدة البيانات | **Supabase**: Postgres مع RLS، ومصادقة، وRealtime، وEdge Functions |
| المساعد «رفيق» | Supabase Edge Function بـ **TypeScript (Deno)**، تستخدم Gemini أو Claude |
| الاستضافة | **Cloudflare Pages** للموقع، و**GitHub Releases** للـ APK |
| البناء والنشر | **GitHub Actions** |
| سكربتات البناء | **Python** في `tools/` |

**أهم الحزم:**
- `supabase_flutter` و`shared_preferences` و`http` و`url_launcher` و`app_links`.
- `google_fonts`، وخط Tajawal مضمَّن.
- `flutter_local_notifications` و`timezone`، و`audioplayers`.
- `hijri` (أم القرى)، و`adhan` (مواقيت الصلاة)، و`geolocator`، و`flutter_compass`.
- `share_plus`.

---

## البنية

- **محلي أولاً:** البيانات الشخصية (الورد والمهام والأهداف والإعدادات) تُحفظ على الجهاز في `SharedPreferences`. عند تسجيل الدخول تُرفع صفاً واحداً (`profiles.data`، jsonb) وتُسحب على أي جهاز. اللغة والمظهر يبقيان على الجهاز ولا يُزامَنان.
- **بيانات المجموعات على الخادم:** الجداول `groups` و`members` و`requests` و`allowed` و`completions` و`nudges`، وكل الصلاحيات بسياسات **RLS** ودوال `security definer`.
- **تحديث مباشر:** قنوات Realtime Broadcast خاصة لكل مجموعة (`group:<code>`).
- **رفيق على الخادم:** مفاتيح الذكاء الاصطناعي في أسرار Supabase فقط، والعدّ اليومي ذرّي في جدول `ai_usage`.
- **أداء الويب:**
  - شاشة تحميل HTML فورية، وتحميل مسبق لملفات التطبيق ومحرك الرسم.
  - الملفات الثابتة تحت مسار جديد مع كل إصدار (`/v/<commit>/`)، فلا يعرض المتصفح نسخة قديمة.
  - وميض (Shimmer) أثناء التحميل.

---

## هيكل المستودع

```
lib/                    كود التطبيق (Dart)
  main.dart             التشغيل والثيم وشاشة البداية
  screens/              الشاشات: الرئيسية، المجموعة، الأسئلة، السور، القارئ، الأذكار، حسابي، رفيق، الجولة التعريفية
  home_parts.dart       أجزاء الرئيسية (حالة المجموعة، الاختصارات)
  prayer.dart qibla.dart                مواقيت الصلاة والقبلة
  calendar.dart goals.dart seasons.dart التقويم والأهداف والمواسم الهجرية
  quiz.dart quiz_data.dart              الأسئلة الدينية وبنكها
  adhkar.dart hadith_data.dart ayat_data.dart   المحتوى بمصادره
  tafsir.dart recitation.dart quran_source.dart  التفسير والتلاوة ونص المصحف
  notifier.dart         جدولة التذكيرات
  account_sync.dart     الدخول والمزامنة
  share_card.dart shimmer.dart          صورة المشاركة والوميض
  i18n.dart             الترجمة الإنجليزية
assets/                 الشعار، والشعار المتحرك، والأصوات، وملف المصحف (اختياري)
supabase/functions/rafeeq/index.ts      دالة المساعد
schema.sql              الجداول والسياسات والدوال
tools/patch_*.py        تعديلات المشروع أثناء البناء (أندرويد، الويب، iOS، التوقيع، pubspec)
web_static/             صفحتا الخصوصية والشروط، وإعدادات التخزين (_headers)
.github/workflows/      البناء والنشر
```

> لا يوجد `pubspec.yaml` ولا مجلدا `android/` و`web/` في المستودع. الـ CI ينشئ مشروع Flutter جديداً في كل بناء، ثم يضيف الحزم وينسخ `lib/` و`assets/`، ويطبّق سكربتات `tools/`.

---

## البناء والنشر

كل `push` إلى `main` يشغّل تلقائياً:

| الملف | ماذا يفعل |
|---|---|
| `cloudflare.yml` | يبني الموقع وينشره على Cloudflare Pages |
| `build-apk.yml` | يبني `app-release.apk` و`app-release.aab` (لـ Google Play)، موقّعين بمفتاح ثابت، ويرفعهما إلى Release `latest` |
| `ios.yml` | يدوي فقط: بناء iOS بدون توقيع |
| `netlify.yml` و`pages.yml` | يدويان (بدائل قديمة) |

**الأسرار المطلوبة في GitHub** (أسماؤها فقط، والقيم لا تُكتب في الكود):
- `CLOUDFLARE_API_TOKEN` و`CLOUDFLARE_ACCOUNT_ID`.
- `ANDROID_KEYSTORE_BASE64` و`ANDROID_KEYSTORE_PASSWORD` و`ANDROID_KEY_ALIAS`.

**أسرار Supabase Edge Functions:** `GEMINI_API_KEY`، أو `ANTHROPIC_API_KEY`.

### إعداد Supabase لأول مرة
١. SQL Editor ← شغّل `schema.sql`.
٢. Authentication ← Providers: فعّل **Anonymous Sign-Ins** و**Google**.
٣. Authentication ← URL Configuration:
   - **Site URL:** رابط الموقع.
   - **Redirect URLs:** `https://<الموقع>/**` و`alrafeeq://login-callback`.
٤. انشر الدالة `rafeeq`، وأضف مفتاح الذكاء الاصطناعي في أسرارها.

### التشغيل محلياً
```bash
flutter create --platforms web,android app && cd app
flutter pub add supabase_flutter shared_preferences url_launcher http google_fonts timezone \
  flutter_local_notifications audioplayers hijri app_links adhan geolocator flutter_compass share_plus
rm -rf lib && cp -r ../lib lib && cp -r ../assets assets
python3 ../tools/patch_pubspec.py pubspec.yaml
flutter run -d chrome
```
وعلى ويندوز يوجد سكربت جاهز: `setup.ps1`.

---

## مصادر المحتوى
- **نص المصحف:** [alquran.cloud](https://alquran.cloud) (الرسم العثماني).
- **التلاوة:** الشيخ علي جابر، من [quran.com](https://quran.com).
- **التفسير:** التفسير الميسر، مجمع الملك فهد لطباعة المصحف الشريف (عبر quran.com).
- **الأذكار:** حصن المسلم للشيخ سعيد بن علي القحطاني، مع أرقام الأحاديث.
- **الأحاديث:** الصحيحان والسنن، مع حكم الشيخ الألباني لغير الصحيحين.
- **مواقيت الصلاة:** تقويم أم القرى (حزمة `adhan`).

## الخصوصية
- الموقع الجغرافي يبقى على الجهاز ولا يُرفع.
- لا يُجمع أي مال داخل التطبيق.
- التفاصيل في `web_static/privacy.html` و`web_static/terms.html`.

## خارطة الطريق
- [ ] نسخة iOS مع الدخول بحساب Apple.
- [ ] النشر على Google Play.
- [ ] قراءة المصحف بدون إنترنت.
- [ ] إشعارات الويب.
- [ ] وضع رمضان.

</div>

---

## English summary

**Alrafeeq Alsaleh** is a completely free Islamic companion app, delivered as a website and an Android app. Its core is the **group Quran khatma**: a host sets a daily portion, members read in-app, tap "I finished" and can nudge one another, with live updates. It also includes:

- A Quran reader with recitation and Al-Muyassar tafsir.
- Adhkar with sources, prayer times and Qibla.
- A sourced Islamic quiz, plus a calendar and goals.
- Shareable verse and hadith images.
- An AI helper, "Rafeeq".

**Stack:**
- Flutter (Dart) for web and Android.
- Supabase: Postgres with RLS, Auth, Realtime and a Deno Edge Function.
- Cloudflare Pages for hosting, and GitHub Actions for CI/CD.

**Live:** https://alrafeeq-alsaleh.pages.dev

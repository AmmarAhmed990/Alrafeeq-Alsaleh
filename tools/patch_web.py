# يحسّن web/index.html: العنوان والوصف، وشاشة تحميل HTML فورية تختفي عند أول إطار من Flutter،
# وتحميل مسبق لملف التطبيق ولمحرك CanvasKit (من نفس النطاق: البناء بـ --no-web-resources-cdn). هذا يسرّع ظهور الصفحة ويعطي Lighthouse عنصراً يقيس عليه (LCP).
import os, re, sys
f = sys.argv[1] if len(sys.argv) > 1 else 'web/index.html'
# رقم الإصدار (أول ٨ أحرف من الـ commit): الملفات الثابتة تُنشر تحت v/<الإصدار>/ فلا يستخدم المتصفح نسخة قديمة محفوظة.
ver = (sys.argv[2] if len(sys.argv) > 2 else os.environ.get('WEB_VERSION', ''))[:8]
s = open(f, encoding='utf8').read()
s = re.sub(r'<html[^>]*>', '<html lang="ar" dir="rtl">', s, count=1)
s = re.sub(r'<title>[^<]*</title>', '<title>الرفيق الصالح</title>', s, count=1)
s = re.sub(r'<meta name="description" content="[^"]*">',
           '<meta name="description" content="الرفيق الصالح: ختمة قرآن جماعية مع أهلك وأصحابك، وورد يومي وأذكار بمصادرها ومواقيت الصلاة. أحب الأعمال إلى الله أدومها وإن قلّ.">', s, count=1)
s = s.replace('content="alrafeeq_alsaleh"', 'content="الرفيق الصالح"')
if 'id="splash"' not in s:
    head = '''  <meta name="theme-color" content="#061611">
  <link rel="preload" href="main.dart.js" as="script">
  <script src="push.js" defer></script>
  <style>
    /* الصفحة rtl، وFlutter يضع عناصر قارئ الشاشة بـ transform بلا left، فتنزاح كلها عن أماكنها إلا إذا كانت حاويته ltr. */
    flt-semantics-host { direction: ltr; }
  </style>
  <link rel="preconnect" href="https://yzxyfpohvjaunjvrtwpw.supabase.co" crossorigin>
  <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
  <script>
    // محرك الرسم (CanvasKit) يُحمَّل بالتوازي مع ملف التطبيق بدل انتظاره. نسخة Chromium أصغر.
    (function () {
      // نفس شرط flutter.js لاختيار نسخة Chromium.
      var chromium = !!(window.Intl && Intl.v8BreakIterator && Intl.Segmenter && window.ImageDecoder);
      var dir = chromium ? 'canvaskit/chromium/' : 'canvaskit/';
      var js = document.createElement('link');
      js.rel = 'modulepreload'; js.href = dir + 'canvaskit.js';
      document.head.appendChild(js);
      var wasm = document.createElement('link');
      wasm.rel = 'preload'; wasm.as = 'fetch'; wasm.href = dir + 'canvaskit.wasm';
      wasm.crossOrigin = 'anonymous'; wasm.type = 'application/wasm';
      document.head.appendChild(wasm);
    })();
  </script>
'''
    s = s.replace('</head>', head + '</head>', 1)
    # شاشة البداية المتحركة (tools/splash.html). خطها Tajawal من ملفات التطبيق نفسها، فلا تنزيل إضافي.
    body = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'splash.html'), encoding='utf8').read()
    base = f'v/{ver}/' if ver else ''
    body = body.replace('__FONT__', ''.join(
        f'@font-face {{ font-family: SplashTajawal; font-weight: {w}; font-display: swap; '
        f'src: url("{base}assets/assets/fonts/Tajawal-{n}.ttf"); }} ' for n, w in (('Regular', 400), ('Bold', 700))))
    s = re.sub(r'(<body[^>]*>)', r'\1\n' + body.replace('\\', '\\\\'), s, count=1)
if ver:
    # صور الصفحة نفسها (الأيقونة) برقم الإصدار
    s = s.replace('href="favicon.png"', f'href="favicon.png?v={ver}"')
    # Flutter يحمّل assets/ (الخطوط والصور) من v/<الإصدار>/assets/ ؛ ينقلها الـ CI بعد البناء.
    boot = os.path.join(os.path.dirname(f), 'flutter_bootstrap.js')
    open(boot, 'w', encoding='utf8').write(
        '{{flutter_js}}\n{{flutter_build_config}}\n'
        f'_flutter.loader.load({{ config: {{ assetBase: "v/{ver}/" }} }});\n')
open(f, 'w', encoding='utf8').write(s)
print('web index patched', ver or '(no version)')

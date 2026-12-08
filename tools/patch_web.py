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
    head = '''  <meta name="theme-color" content="#0A2C21">
  <link rel="preload" href="main.dart.js" as="script">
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
  <style>
    html, body { margin: 0; background: #0A2C21; }
    #splash { position: fixed; inset: 0; display: flex; flex-direction: column; align-items: center;
      justify-content: center; gap: 18px; background: #0A2C21; color: rgba(255,255,255,.85);
      font-family: system-ui, -apple-system, "Segoe UI", Tahoma, sans-serif; transition: opacity .35s ease; z-index: 9; }
    #splash img { width: 112px; height: 112px; border-radius: 28px; }
    #splash h1 { margin: 0; font-size: 22px; font-weight: 700; }
    #splash p { margin: 0; font-size: 14px; opacity: .7; }
    #splash.hide { opacity: 0; pointer-events: none; }
  </style>
'''
    s = s.replace('</head>', head + '</head>', 1)
    body = '''  <div id="splash">
    <img src="icons/Icon-192.png" alt="الرفيق الصالح" width="112" height="112">
    <h1>الرفيق الصالح</h1>
    <p id="greet" style="opacity:.85;font-size:16px"></p>
    <p>أحب الأعمال إلى الله أدومها وإن قلّ</p>
  </div>
  <script>
    // تحية المستخدم المسجّل باسمه الأول (يحفظه التطبيق في greet_name ويحذفه عند الخروج).
    try {
      var n = JSON.parse(localStorage.getItem('flutter.greet_name') || 'null');
      if (n) {
        var h = new Date().getHours(), en = JSON.parse(localStorage.getItem('flutter.lang') || 'null') === 'en';
        var g = (h >= 4 && h < 12) ? (en ? 'Good morning' : 'صباح الخير') : (en ? 'Good evening' : 'مساء الخير');
        document.getElementById('greet').textContent = en ? g + ', ' + n : g + ' يا ' + n;
      } else {
        document.getElementById('greet').remove();
      }
    } catch (e) {}
    window.addEventListener('flutter-first-frame', function () {
      var el = document.getElementById('splash');
      if (el) { el.classList.add('hide'); setTimeout(function () { el.remove(); }, 400); }
    });
  </script>
'''
    s = re.sub(r'(<body[^>]*>)', r'\1\n' + body.replace('\\', '\\\\'), s, count=1)
if ver:
    # صور الصفحة نفسها (الأيقونة وشاشة التحميل) برقم الإصدار
    s = s.replace('href="favicon.png"', f'href="favicon.png?v={ver}"')
    s = s.replace('src="icons/Icon-192.png"', f'src="icons/Icon-192.png?v={ver}"')
    # Flutter يحمّل assets/ (الخطوط والصور) من v/<الإصدار>/assets/ ؛ ينقلها الـ CI بعد البناء.
    boot = os.path.join(os.path.dirname(f), 'flutter_bootstrap.js')
    open(boot, 'w', encoding='utf8').write(
        '{{flutter_js}}\n{{flutter_build_config}}\n'
        f'_flutter.loader.load({{ config: {{ assetBase: "v/{ver}/" }} }});\n')
open(f, 'w', encoding='utf8').write(s)
print('web index patched', ver or '(no version)')

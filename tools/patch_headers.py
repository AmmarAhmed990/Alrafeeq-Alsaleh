# يضيف Content-Security-Policy إلى _headers بعد بناء الويب.
# السكربتات المضمّنة في index.html تُسمح ببصمتها (sha256) فقط، فلا يعمل أي سكربت محقون.
# الاستخدام: python3 tools/patch_headers.py build/web
import base64, hashlib, os, re, sys

root = sys.argv[1] if len(sys.argv) > 1 else 'build/web'
html = open(os.path.join(root, 'index.html'), encoding='utf8', newline='').read()
inline = re.findall(r'<script(?![^>]*\bsrc=)[^>]*>(.*?)</script>', html, re.S)
hashes = ' '.join("'sha256-%s'" % base64.b64encode(hashlib.sha256(s.encode('utf8')).digest()).decode() for s in inline)

SB = 'yzxyfpohvjaunjvrtwpw.supabase.co'
csp = '; '.join([
    "default-src 'self'",
    # wasm-unsafe-eval: محرك الرسم CanvasKit (لا يسمح بـ eval للجافاسكربت)
    f"script-src 'self' 'wasm-unsafe-eval' {hashes}".strip(),
    "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com",
    "font-src 'self' data: https://fonts.gstatic.com",
    "img-src 'self' data: blob:",
    "media-src 'self' blob: https://download.quranicaudio.com",
    f"connect-src 'self' data: blob: https://{SB} wss://{SB} https://api.quran.com https://api.qurancdn.com "
    "https://api.alquran.cloud https://fonts.gstatic.com https://download.quranicaudio.com",
    "worker-src 'self' blob:",
    "manifest-src 'self'",
    "object-src 'none'",
    "base-uri 'self'",
    "form-action 'self'",
    "frame-ancestors 'none'",
    'upgrade-insecure-requests',
])
line = '  Content-Security-Policy: ' + csp
if len(line) > 2000:
    raise SystemExit('CSP line is longer than the 2000 characters Cloudflare Pages allows')
f = os.path.join(root, '_headers')
s = open(f, encoding='utf8').read()
if 'Content-Security-Policy:' not in s:
    s, n = re.subn(r'^/\*\n', lambda m: m.group(0) + line + '\n', s, count=1, flags=re.M)
    if n == 0:
        raise SystemExit('no /* rule in _headers')
    open(f, 'w', encoding='utf8').write(s)
print('CSP added,', len(inline), 'inline script hashes')

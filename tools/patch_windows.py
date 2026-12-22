# يجهّز مشروع ويندوز (نسخة الكمبيوتر: مواقيت الصلاة فقط): الأصول والخط، حجم النافذة وعنوانها، واسم البرنامج.
# الاستخدام: python tools/patch_windows.py <مجلد المشروع>
import os, sys

root = sys.argv[1] if len(sys.argv) > 1 else '.'
NAME = 'الرفيق الصالح'


def edit(path, pairs):
    path = os.path.join(root, path)
    s = open(path, encoding='utf-8').read()
    for a, b in pairs:
        if a not in s:
            sys.exit('patch_windows: not found in %s: %s' % (path, a))
        s = s.replace(a, b, 1)
    open(path, 'w', encoding='utf-8', newline='\n').write(s)


fonts = {'Regular': '', 'Medium': '          weight: 500\n', 'Bold': '          weight: 700\n'}
block = '\n\n  assets:\n    - assets/icon/brand.png\n    - assets/icon/icon.png\n'
if all(os.path.exists(os.path.join(root, 'assets/fonts/Tajawal-%s.ttf' % n)) for n in fonts):
    block += '\n  fonts:\n    - family: Tajawal\n      fonts:\n'
    for n, w in fonts.items():
        block += '        - asset: assets/fonts/Tajawal-%s.ttf\n%s' % (n, w)
else:
    print('fonts missing, using system font')
marker = 'uses-material-design: true'
edit('pubspec.yaml', [(marker, marker + block)])

title = ''.join(c if ord(c) < 128 else '\\u%04x' % ord(c) for c in NAME)
edit('windows/runner/main.cpp', [
    ('Size size(1280, 720)', 'Size size(440, 660)'),
    ('window.Create(L"alrafeeq_prayer"', 'window.Create(L"%s"' % title),
])
edit('windows/runner/Runner.rc', [
    ('VALUE "FileDescription", "alrafeeq_prayer"', 'VALUE "FileDescription", "%s"' % NAME),
])
print('windows project ready')

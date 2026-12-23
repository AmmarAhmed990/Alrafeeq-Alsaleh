# يضيف الأصول والخط إلى pubspec.yaml. الخط يُضاف فقط إذا نزلت ملفاته.
import os, sys
f = sys.argv[1] if len(sys.argv) > 1 else 'pubspec.yaml'
s = open(f, encoding='utf8').read()
marker = 'uses-material-design: true'
block = '\n\n  assets:\n    - assets/quran/\n    - assets/quran_ar/\n    - assets/quran_en/\n    - assets/hadith/\n    - assets/icon/\n    - assets/loading/\n    - assets/sounds/\n'
need = ['Regular', 'Medium', 'Bold']
if all(os.path.exists('assets/fonts/Tajawal-%s.ttf' % n) and os.path.getsize('assets/fonts/Tajawal-%s.ttf' % n) > 10000 for n in need):
    block += ('\n  fonts:\n    - family: Tajawal\n      fonts:\n'
              '        - asset: assets/fonts/Tajawal-Regular.ttf\n'
              '        - asset: assets/fonts/Tajawal-Medium.ttf\n          weight: 500\n'
              '        - asset: assets/fonts/Tajawal-Bold.ttf\n          weight: 700\n')
    print('fonts enabled')
else:
    print('fonts missing, using system font')
s = s.replace(marker, marker + block, 1)
open(f, 'w', encoding='utf8').write(s)

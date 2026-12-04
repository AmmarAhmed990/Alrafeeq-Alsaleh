# يوقّع نسخة الإصدار بمفتاح ثابت إذا وُجدت أسراره في البيئة، وإلا يبقى توقيع debug.
# المتغيرات: ANDROID_KEYSTORE_PATH, ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_ALIAS
import os, re, sys

root = sys.argv[1] if len(sys.argv) > 1 else '.'
if not os.environ.get('ANDROID_KEYSTORE_PATH'):
    print('no release keystore, keeping debug signing')
    sys.exit(0)
f = os.path.join(root, 'android', 'app', 'build.gradle.kts')
s = open(f, encoding='utf8').read()
if 'create("release")' not in s:
    block = '''    signingConfigs {
        create("release") {
            storeFile = file(System.getenv("ANDROID_KEYSTORE_PATH"))
            storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
            keyAlias = System.getenv("ANDROID_KEY_ALIAS")
            keyPassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
        }
    }

    buildTypes {'''
    s, n = re.subn(r'    buildTypes \{', block, s, count=1)
    if n == 0:
        raise SystemExit('buildTypes not found')
    s, n = re.subn(r'signingConfig = signingConfigs\.getByName\("debug"\)',
                   'signingConfig = signingConfigs.getByName("release")', s, count=1)
    if n == 0:
        raise SystemExit('debug signingConfig not found')
    open(f, 'w', encoding='utf8').write(s)
print('release signing enabled')

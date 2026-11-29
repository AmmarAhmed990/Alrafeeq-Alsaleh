# يجهز مشروع أندرويد للتنبيهات: desugaring + الصلاحيات + مستقبلات التنبيه.
import os, re, sys

root = sys.argv[1] if len(sys.argv) > 1 else '.'
app = os.path.join(root, 'android', 'app')

# 1) Gradle
for name in ('build.gradle.kts', 'build.gradle'):
    f = os.path.join(app, name)
    if not os.path.exists(f):
        continue
    s = open(f, encoding='utf8').read()
    kts = name.endswith('.kts')
    if 'desugar_jdk_libs' not in s:
        flag = 'isCoreLibraryDesugaringEnabled = true' if kts else 'coreLibraryDesugaringEnabled true'
        s, n = re.subn(r'(compileOptions\s*\{)', r'\1\n        ' + flag, s, count=1)
        if n == 0:
            raise SystemExit('compileOptions not found in ' + name)
        dep = ('\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")\n}\n'
               if kts else
               "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.5'\n}\n")
        s += dep
        open(f, 'w', encoding='utf8').write(s)
    print('patched', name)
    break
else:
    raise SystemExit('no app gradle file')

# 2) Manifest
m = os.path.join(app, 'src', 'main', 'AndroidManifest.xml')
t = open(m, encoding='utf8').read()
perms = ['android.permission.POST_NOTIFICATIONS', 'android.permission.RECEIVE_BOOT_COMPLETED',
         'android.permission.VIBRATE']
add = ''.join('    <uses-permission android:name="%s"/>\n' % p for p in perms if p not in t)
if add:
    t = t.replace('<application', add + '    <application', 1)
if 'ScheduledNotificationReceiver' not in t:
    rec = '''        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
    '''
    t = t.replace('</application>', rec + '</application>', 1)
open(m, 'w', encoding='utf8').write(t)
print('patched manifest')

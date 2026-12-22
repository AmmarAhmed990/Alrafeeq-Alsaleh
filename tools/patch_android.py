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
         'android.permission.VIBRATE',
         # مواقيت الصلاة: الموقع التقريبي/الدقيق (اختياري، يمكن اختيار المدينة بدلاً منه)،
         # وتنبيه قبل الأذان بالدقيقة إن سمح المستخدم
         'android.permission.ACCESS_COARSE_LOCATION', 'android.permission.ACCESS_FINE_LOCATION',
         'android.permission.SCHEDULE_EXACT_ALARM']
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

# 3) وضع التركيز: قناة أصلية لـ «عدم الإزعاج» وإبقاء الشاشة مضاءة
import glob
t = open(m, encoding='utf8').read()
if 'ACCESS_NOTIFICATION_POLICY' not in t:
    t = t.replace('<application', '<uses-permission android:name="android.permission.ACCESS_NOTIFICATION_POLICY"/>\n    <application', 1)
    open(m, 'w', encoding='utf8').write(t)

acts = glob.glob(os.path.join(app, 'src', 'main', 'kotlin', '**', 'MainActivity.kt'), recursive=True)
if not acts:
    raise SystemExit('MainActivity.kt not found')
act = acts[0]
pkg = re.search(r'^package\s+([\w.]+)', open(act, encoding='utf8').read(), re.M).group(1)
open(act, 'w', encoding='utf8').write('''package %s

import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var previousFilter: Int? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "alrafeeq/focus")
            .setMethodCallHandler { call, result ->
                val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                val granted = Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
                    nm.isNotificationPolicyAccessGranted
                when (call.method) {
                    "hasAccess" -> result.success(granted)
                    "openSettings" -> {
                        try {
                            startActivity(
                                Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            )
                        } catch (e: Exception) {}
                        result.success(true)
                    }
                    "enable" -> {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        if (granted) {
                            if (previousFilter == null) previousFilter = nm.currentInterruptionFilter
                            nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALARMS)
                        }
                        result.success(granted)
                    }
                    "disable" -> {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        if (granted && previousFilter != null) {
                            nm.setInterruptionFilter(previousFilter!!)
                        }
                        previousFilter = null
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        // لا نترك الجوال على «عدم الإزعاج» إذا أُغلق التطبيق أثناء التركيز.
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (previousFilter != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
            nm.isNotificationPolicyAccessGranted) {
            nm.setInterruptionFilter(previousFilter!!)
        }
        super.onDestroy()
    }
}
''' % pkg)
print('patched MainActivity', pkg)

# 4) رابط الرجوع بعد تسجيل الدخول بـ Google: alrafeeq://login-callback
t = open(m, encoding='utf8').read()
if 'android:scheme="alrafeeq"' not in t:
    deep = '''            <intent-filter>
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                <data android:scheme="alrafeeq" android:host="login-callback"/>
            </intent-filter>
'''
    i = t.find('</intent-filter>')
    if i < 0:
        raise SystemExit('no intent-filter in manifest')
    i += len('</intent-filter>\n')
    t = t[:i] + deep + t[i:]
    open(m, 'w', encoding='utf8').write(t)
print('patched deep link')

# 5) الأمان: لا نسخ احتياطي لبيانات التطبيق (جلسة الدخول محفوظة فيها)، ولا اتصال HTTP غير مشفّر.
t = open(m, encoding='utf8').read()
for attr in ('android:allowBackup="false"', 'android:fullBackupContent="false"', 'android:usesCleartextTraffic="false"'):
    if attr.split('=')[0] not in t:
        t = t.replace('<application', '<application\n        ' + attr, 1)
open(m, 'w', encoding='utf8').write(t)
print('patched backup + cleartext')

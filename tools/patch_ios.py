# يجهز مشروع iOS الذي يولّده `flutter create`:
# اسم التطبيق، رابط العودة alrafeeq:// (للدخول بـ Google وApple)، أوصاف أذونات الموقع،
# وتشغيل التلاوة في الخلفية، وأقل إصدار iOS تطلبه الحزم.
import os, re, sys

root = sys.argv[1] if len(sys.argv) > 1 else '.'
plist = os.path.join(root, 'ios', 'Runner', 'Info.plist')
s = open(plist, encoding='utf8').read()


def set_key(s, key, value_xml):
    """يضيف المفتاح أو يستبدل قيمته داخل <dict> الرئيسي."""
    pat = re.compile(r'<key>' + re.escape(key) + r'</key>\s*(<string>[^<]*</string>|<array>.*?</array>|<true/>|<false/>)', re.S)
    if pat.search(s):
        return pat.sub(lambda m: '<key>' + key + '</key>\n\t' + value_xml, s, count=1)
    i = s.rindex('</dict>')
    return s[:i] + '\t<key>' + key + '</key>\n\t' + value_xml + '\n' + s[i:]


s = set_key(s, 'CFBundleDisplayName', '<string>الرفيق الصالح</string>')
s = set_key(s, 'CFBundleName', '<string>الرفيق الصالح</string>')
s = set_key(s, 'CFBundleDevelopmentRegion', '<string>ar</string>')
s = set_key(s, 'CFBundleURLTypes', '''<array>
\t\t<dict>
\t\t\t<key>CFBundleURLName</key>
\t\t\t<string>com.alrafeeq.login</string>
\t\t\t<key>CFBundleURLSchemes</key>
\t\t\t<array>
\t\t\t\t<string>alrafeeq</string>
\t\t\t</array>
\t\t</dict>
\t</array>''')
s = set_key(s, 'NSLocationWhenInUseUsageDescription',
            '<string>نستخدم موقعك لحساب مواقيت الصلاة واتجاه القبلة. يبقى الموقع على جهازك فقط.</string>')
s = set_key(s, 'UIBackgroundModes', '<array>\n\t\t<string>audio</string>\n\t</array>')
s = set_key(s, 'ITSAppUsesNonExemptEncryption', '<false/>')
open(plist, 'w', encoding='utf8').write(s)
print('patched Info.plist')

# أقل إصدار iOS: 13 (تطلبه حزم مثل geolocator وflutter_local_notifications)
podfile = os.path.join(root, 'ios', 'Podfile')
if os.path.exists(podfile):
    p = open(podfile, encoding='utf8').read()
    p = re.sub(r"^#?\s*platform :ios, '[\d.]+'", "platform :ios, '13.0'", p, count=1, flags=re.M)
    open(podfile, 'w', encoding='utf8').write(p)
    print('patched Podfile')
pbx = os.path.join(root, 'ios', 'Runner.xcodeproj', 'project.pbxproj')
if os.path.exists(pbx):
    x = open(pbx, encoding='utf8').read()
    x = re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [\d.]+;', 'IPHONEOS_DEPLOYMENT_TARGET = 13.0;', x)
    open(pbx, 'w', encoding='utf8').write(x)
    print('patched deployment target')

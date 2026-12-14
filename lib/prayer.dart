import 'dart:async';

import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'adhkar.dart';
import 'calendar.dart' show gregorianMonths, hijriMonths, hijriOf;
import 'data.dart';
import 'i18n.dart';
import 'notifier.dart';
import 'qibla.dart';
import 'responsive.dart';
import 'screens/adhkar_screen.dart';
import 'widgets.dart';

/// مفاتيح الموقع في prefs. الموقع يبقى على الجهاز ولا يُرسل لأي خادم.
class PKey {
  static const lat = 'pt_lat', lng = 'pt_lng', city = 'pt_city';
}

/// مدن جاهزة (المملكة العربية السعودية) لمن لا يريد مشاركة موقعه.
const prayerCities = <(String, double, double)>[
  ('مكة المكرمة', 21.4225, 39.8262),
  ('المدينة المنورة', 24.4672, 39.6111),
  ('الرياض', 24.7136, 46.6753),
  ('جدة', 21.4858, 39.1925),
  ('الدمام', 26.4207, 50.0888),
  ('الخبر', 26.2172, 50.1971),
  ('الأحساء', 25.3833, 49.5833),
  ('الجبيل', 27.0046, 49.6460),
  ('الطائف', 21.2703, 40.4158),
  ('ينبع', 24.0890, 38.0637),
  ('بريدة', 26.3260, 43.9750),
  ('عنيزة', 26.0840, 43.9930),
  ('حائل', 27.5114, 41.7208),
  ('تبوك', 28.3838, 36.5550),
  ('أبها', 18.2164, 42.5053),
  ('خميس مشيط', 18.3000, 42.7333),
  ('جازان', 16.8892, 42.5511),
  ('نجران', 17.5656, 44.2289),
  ('الباحة', 20.0129, 41.4677),
  ('عرعر', 30.9753, 41.0381),
  ('سكاكا', 29.9697, 40.2064),
];

/// الصلوات الخمس بالترتيب (بدون الشروق).
const prayerNames = ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];

bool hasLocation(SharedPreferences p) => p.getDouble(PKey.lat) != null && p.getDouble(PKey.lng) != null;

/// مواقيت يوم معيّن بطريقة تقويم أم القرى.
PrayerTimes? prayerTimesFor(SharedPreferences p, DateTime day) {
  final lat = p.getDouble(PKey.lat), lng = p.getDouble(PKey.lng);
  if (lat == null || lng == null) return null;
  final params = CalculationMethod.umm_al_qura.getParameters();
  return PrayerTimes(Coordinates(lat, lng), DateComponents(day.year, day.month, day.day), params);
}

/// أوقات الصلوات الخمس ليوم معيّن.
List<DateTime> fivePrayers(PrayerTimes t) => [t.fajr, t.dhuhr, t.asr, t.maghrib, t.isha];

Future<void> setCity(SharedPreferences p, String name, double lat, double lng) async {
  await p.setDouble(PKey.lat, lat);
  await p.setDouble(PKey.lng, lng);
  await p.setString(PKey.city, name);
  await Notifier.apply(p);
}

/// يطلب الموقع الحالي من الجهاز أو المتصفح. يرجع رسالة خطأ أو null عند النجاح.
Future<String?> useMyLocation(SharedPreferences p) async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return tr('خدمة الموقع مغلقة في جهازك.');
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      return tr('لم يُسمح للتطبيق بالوصول إلى الموقع. يمكنك اختيار مدينتك من القائمة.');
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 20)),
    );
    // نحفظ الإحداثيات بدقة تقريبية (منزلتان عشريتان ≈ ١ كم)
    double r(double v) => (v * 100).roundToDouble() / 100;
    await setCity(p, tr('موقعي الحالي'), r(pos.latitude), r(pos.longitude));
    return null;
  } catch (_) {
    return tr('تعذّر تحديد موقعك. اختر مدينتك من القائمة.');
  }
}

/// نافذة اختيار المدينة أو الموقع الحالي.
Future<bool> pickPrayerLocation(BuildContext context, SharedPreferences p) async {
  final picked = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: cardColor(context),
    builder: (c) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      builder: (_, scroll) => ListView(controller: scroll, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(tr('اختر مدينتك'), style: Theme.of(c).textTheme.titleMedium),
        ),
        ListTile(
          leading: Icon(Icons.my_location, color: Theme.of(c).colorScheme.primary),
          title: Text(tr('استخدم موقعي الحالي')),
          subtitle: Text(tr('يبقى الموقع على جهازك ولا يُرسل لأي جهة.')),
          onTap: () async {
            final err = await useMyLocation(p);
            if (!c.mounted) return;
            if (err != null) {
              ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(err)));
            } else {
              Navigator.pop(c, true);
            }
          },
        ),
        const Divider(),
        for (final city in prayerCities)
          ListTile(
            title: Text(tr(city.$1)),
            trailing: p.getString(PKey.city) == city.$1 ? const Icon(Icons.check) : null,
            onTap: () async {
              await setCity(p, city.$1, city.$2, city.$3);
              if (c.mounted) Navigator.pop(c, true);
            },
          ),
      ]),
    ),
  );
  return picked ?? false;
}

String _hm(BuildContext c, DateTime t) => TimeOfDay.fromDateTime(t).format(c);

/// بطاقة مواقيت الصلاة في الرئيسية: الصلوات الخمس والصلاة القادمة مع العدّ التنازلي.
/// «الأحد ١٤ ديسمبر · ٢٣ جمادى الآخرة ١٤٤٨هـ»
String todayLabel(DateTime d) {
  const days = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
  final g = '${tr(days[d.weekday - 1])} ${arNum(d.day)} ${tr(gregorianMonths[d.month - 1])}';
  final h = hijriOf(d);
  return h == null ? g : '$g · ${arNum(h.hDay)} ${tr(hijriMonths[h.hMonth - 1])} ${arNum(h.hYear)}هـ';
}

/// زر صغير بحدود ناعمة (المدينة، القبلة).
Widget _pill(BuildContext context, IconData icon, String label, VoidCallback onTap) {
  final cs = Theme.of(context).colorScheme;
  return OutlinedButton.icon(
    onPressed: onTap,
    style: OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      visualDensity: VisualDensity.compact,
      side: BorderSide(color: cs.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    icon: Icon(icon, size: 18),
    label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
  );
}

class PrayerTimesCard extends StatefulWidget {
  final SharedPreferences prefs;
  const PrayerTimesCard({super.key, required this.prefs});

  @override
  State<PrayerTimesCard> createState() => _PrayerTimesCardState();
}

class _PrayerTimesCardState extends State<PrayerTimesCard> {
  Timer? tick;

  @override
  void initState() {
    super.initState();
    tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.prefs;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    if (!hasLocation(p)) {
      return Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.mosque_outlined, color: cs.primary),
            const SizedBox(width: 8),
            Text(tr('مواقيت الصلاة'), style: tt.titleMedium),
          ]),
          const SizedBox(height: 8),
          Text(tr('حدد مدينتك لعرض مواقيت الصلاة والتذكير قبل الأذان بعشر دقائق.'),
              style: TextStyle(color: cs.onSurfaceVariant)),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () async {
              if (await pickPrayerLocation(context, p) && mounted) setState(() {});
            },
            icon: const Icon(Icons.location_on_outlined),
            label: Text(tr('حدد مدينتك')),
          ),
        ]),
      );
    }

    final now = DateTime.now();
    final today = prayerTimesFor(p, now)!;
    final times = fivePrayers(today);
    var nextIdx = times.indexWhere((t) => t.isAfter(now));
    var nextTime = nextIdx >= 0 ? times[nextIdx] : prayerTimesFor(p, now.add(const Duration(days: 1)))!.fajr;
    if (nextIdx < 0) nextIdx = 0;
    final left = nextTime.difference(now);
    final h = left.inHours, m = left.inMinutes % 60;
    final leftText = h > 0 ? trf('بعد {0} س و{1} د', [arNum(h), arNum(m)]) : trf('بعد {0} دقيقة', [arNum(m + 1)]);

    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // العنوان وتاريخ اليوم (ميلادي وهجري) في سطر هادئ تحته
        Row(children: [
          Icon(Icons.mosque_outlined, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('مواقيت الصلاة'), style: tt.titleMedium),
              Text(todayLabel(now),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        // المدينة والقبلة كزرّين صغيرين متساويين
        Row(children: [
          Expanded(
            child: _pill(
              context,
              Icons.location_on_outlined,
              tr(p.getString(PKey.city) ?? 'موقعي الحالي'),
              () async {
                if (await pickPrayerLocation(context, p) && mounted) setState(() {});
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _pill(
              context,
              Icons.explore_outlined,
              tr('القبلة'),
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => QiblaScreen(prefs: p))),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('الصلاة القادمة'), style: TextStyle(color: cs.onPrimaryContainer, fontSize: 13)),
                Text(tr(prayerNames[nextIdx]),
                    style: GoogleFonts.amiri(fontSize: 24, fontWeight: FontWeight.bold, color: cs.onPrimaryContainer)),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(_hm(context, nextTime),
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: cs.onPrimaryContainer)),
              Text(leftText, style: TextStyle(color: cs.onPrimaryContainer, fontSize: 13)),
            ]),
          ]),
        ),
        const SizedBox(height: 10),
        Row(children: [
          for (var i = 0; i < 5; i++)
            Expanded(
              child: Column(children: [
                Text(tr(prayerNames[i]),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: i == nextIdx ? FontWeight.bold : FontWeight.w500,
                      color: i == nextIdx ? cs.primary : cs.onSurfaceVariant,
                    )),
                const SizedBox(height: 2),
                Text(_hm(context, times[i]),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: i == nextIdx ? FontWeight.bold : FontWeight.normal,
                      color: i == nextIdx ? cs.primary : cs.onSurface,
                    )),
              ]),
            ),
        ]),
        const SizedBox(height: 10),
        Text(trf('الشروق {0} · حسب تقويم أم القرى', [_hm(context, today.sunrise)]),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
        const SizedBox(height: 4),
        Center(
          child: TextButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => AdhkarScreen(category: adhanDuas),
            )),
            icon: const Icon(Icons.volunteer_activism_outlined, size: 18),
            label: Text(tr('أدعية بين الأذان والإقامة')),
          ),
        ),
      ]),
    );
  }
}

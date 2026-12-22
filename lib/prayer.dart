import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'adhkar.dart';
import 'data.dart';
import 'desktop_download.dart';
import 'i18n.dart';
import 'prayer_core.dart';
import 'qibla.dart';
import 'screens/adhkar_screen.dart';
import 'widgets.dart';

export 'prayer_core.dart';

String _hm(BuildContext c, DateTime t) => arText(TimeOfDay.fromDateTime(t).format(c));

/// زر صغير بحدود ناعمة (المدينة، القبلة).
Widget _pill(BuildContext context, IconData icon, String label, VoidCallback onTap) {
  final cs = Theme.of(context).colorScheme;
  return OutlinedButton.icon(
    onPressed: onTap,
    style: OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      visualDensity: VisualDensity.compact,
      side: BorderSide(color: cs.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    icon: Icon(icon, size: 18),
    label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
  );
}

/// بطاقة مواقيت الصلاة في الرئيسية: الصلوات الخمس والصلاة القادمة مع العدّ التنازلي.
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
          Text(tr('حدد مدينتك لعرض مواقيت الصلاة والتذكير قبل الأذان بعشر دقائق'),
              style: TextStyle(color: cs.onSurfaceVariant)),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () async {
              if (await pickPrayerLocation(context, p) && mounted) setState(() {});
            },
            icon: const Icon(Icons.location_on_outlined),
            label: Text(tr('حدد مدينتك')),
          ),
          const DesktopDownloadButton(),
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
                  style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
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
        const SizedBox(height: 12),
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
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w500, color: cs.onPrimaryContainer)),
              Text(leftText, style: TextStyle(color: cs.onPrimaryContainer, fontSize: 13)),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          for (var i = 0; i < 5; i++)
            Expanded(
              child: Column(children: [
                Text(tr(prayerNames[i]),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: i == nextIdx ? FontWeight.w500 : FontWeight.w400,
                      color: i == nextIdx ? cs.primary : cs.onSurfaceVariant,
                    )),
                const SizedBox(height: 2),
                Text(_hm(context, times[i]),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: i == nextIdx ? FontWeight.w500 : FontWeight.normal,
                      color: i == nextIdx ? cs.primary : cs.onSurface,
                    )),
              ]),
            ),
        ]),
        const SizedBox(height: 12),
        Text(trf('الشروق {0} · حسب تقويم أم القرى', [_hm(context, today.sunrise)]),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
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
        const DesktopDownloadButton(),
      ]),
    );
  }
}

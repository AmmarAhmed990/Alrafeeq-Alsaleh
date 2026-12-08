import 'dart:math' as math;

import 'package:adhan/adhan.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';
import 'i18n.dart';
import 'prayer.dart';
import 'widgets.dart';

/// اتجاه القبلة من موقع مواقيت الصلاة المحفوظ على الجهاز.
/// في الجوال: بوصلة حية. في الويب أو عند غياب المستشعر: الزاوية من الشمال.
class QiblaScreen extends StatelessWidget {
  final SharedPreferences prefs;
  const QiblaScreen({super.key, required this.prefs});

  static const _kaaba = (21.4225, 39.8262);

  /// المسافة إلى مكة بالكيلومتر (هافرساين).
  static double distanceKm(double lat, double lng) {
    double r(double d) => d * math.pi / 180;
    final dLat = r(_kaaba.$1 - lat), dLng = r(_kaaba.$2 - lng);
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(r(lat)) * math.cos(r(_kaaba.$1)) * math.pow(math.sin(dLng / 2), 2);
    return 6371 * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final lat = prefs.getDouble(PKey.lat), lng = prefs.getDouble(PKey.lng);
    return Scaffold(
      appBar: AppBar(title: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.explore_outlined), SizedBox(width: 8), Text(tr('اتجاه القبلة'))])),
      body: lat == null || lng == null
          ? Center(child: Text(tr('حدد مدينتك أولاً من بطاقة مواقيت الصلاة.')))
          : Builder(builder: (context) {
              final bearing = Qibla(Coordinates(lat, lng)).direction;
              final km = distanceKm(lat, lng).round();
              final info = Column(mainAxisSize: MainAxisSize.min, children: [
                Text(trf('{0}° من الشمال باتجاه عقارب الساعة', [arNum(bearing.round())]),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(trf('{0} · تبعد عن مكة المكرمة {1} كم', [tr(prefs.getString(PKey.city) ?? 'موقعي الحالي'), arNum(km)]),
                    textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
              ]);
              final stream = kIsWeb ? null : FlutterCompass.events;
              return PageColumn(children: [
                Panel(
                  child: stream == null
                      ? _static(context, bearing, info)
                      : StreamBuilder<CompassEvent>(
                          stream: stream,
                          builder: (context, s) {
                            final heading = s.data?.heading;
                            if (s.hasError || (s.connectionState == ConnectionState.active && heading == null)) {
                              return _static(context, bearing, info);
                            }
                            if (heading == null) {
                              return const Padding(
                                padding: EdgeInsets.all(40),
                                child: Center(child: CircularProgressIndicator()),
                              );
                            }
                            final diff = ((bearing - heading) % 360 + 360) % 360;
                            final aligned = diff < 5 || diff > 355;
                            return Column(children: [
                              Text(
                                aligned ? tr('أنت متجه إلى القبلة') : tr('أدر الجوال حتى يشير السهم إلى الأعلى'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: aligned ? cs.primary : cs.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 16),
                              _Dial(north: -heading, qibla: bearing - heading, aligned: aligned),
                              const SizedBox(height: 16),
                              info,
                              const SizedBox(height: 8),
                              Text(tr('ضع الجوال مستوياً، وابتعد عن المعادن والمغناطيس.'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                            ]);
                          },
                        ),
                ),
              ]);
            }),
    );
  }

  Widget _static(BuildContext context, double bearing, Widget info) {
    final cs = Theme.of(context).colorScheme;
    return Column(children: [
      _Dial(north: 0, qibla: bearing, aligned: false),
      const SizedBox(height: 16),
      info,
      const SizedBox(height: 8),
      Text(tr('البوصلة الحية متاحة في تطبيق أندرويد. هنا: وجّه حرف الشمال نحو الشمال الحقيقي، فيشير السهم إلى القبلة.'),
          textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
    ]);
  }
}

/// قرص البوصلة: [north] زاوية الشمال، [qibla] زاوية القبلة (بالدرجات، 0 = أعلى الشاشة).
class _Dial extends StatelessWidget {
  final double north, qibla;
  final bool aligned;
  const _Dial({required this.north, required this.qibla, required this.aligned});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    double rad(double d) => d * math.pi / 180;
    const size = 260.0;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: aligned ? cs.primaryContainer : cs.surfaceContainerHighest.withOpacity(0.5),
            border: Border.all(color: cs.outlineVariant, width: 2),
          ),
        ),
        // حروف الجهات تدور مع الشمال
        Transform.rotate(
          angle: rad(north),
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(children: [
              for (final (label, a) in [('N', 0.0), ('E', 90.0), ('S', 180.0), ('W', 270.0)])
                Align(
                  alignment: Alignment(math.sin(rad(a)) * 0.86, -math.cos(rad(a)) * 0.86),
                  child: Transform.rotate(
                    angle: -rad(north),
                    child: Text(label,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: label == 'N' ? Colors.red.shade700 : cs.onSurfaceVariant,
                        )),
                  ),
                ),
            ]),
          ),
        ),
        // سهم القبلة
        Transform.rotate(
          angle: rad(qibla),
          child: SizedBox(
            width: size,
            height: size,
            child: Column(children: [
              const SizedBox(height: 34),
              Icon(Icons.mosque, size: 34, color: cs.primary),
              Expanded(
                child: Container(width: 4, margin: const EdgeInsets.only(bottom: size / 2), color: cs.primary),
              ),
            ]),
          ),
        ),
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(shape: BoxShape.circle, color: cs.primary),
        ),
      ]),
    );
  }
}

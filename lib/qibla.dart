import 'dart:async';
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
import 'compass_bridge_stub.dart' if (dart.library.js_interop) 'compass_bridge_web.dart';

/// اتجاه القبلة من موقع مواقيت الصلاة المحفوظ على الجهاز.
/// أندرويد: بوصلة حية (flutter_compass). الويب على الجوال: بوصلة حية من مستشعر المتصفح
/// (الآيفون يطلب إذناً بضغطة). الكمبيوتر أو عند غياب المستشعر: الزاوية من الشمال.
class QiblaScreen extends StatefulWidget {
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
  State<QiblaScreen> createState() => _QiblaScreenState();
}

enum _Web { idle, needsPermission, waiting, live, none }

class _QiblaScreenState extends State<QiblaScreen> {
  SharedPreferences get prefs => widget.prefs;
  StreamSubscription<CompassEvent>? _sub;
  double? heading; // درجات من الشمال باتجاه عقارب الساعة (مُنعَّمة)
  bool noSensor = false;
  _Web web = _Web.idle;
  Timer? _timeout;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      _startWeb(); // أندرويد يرسل الاتجاه مباشرة، والآيفون يحتاج ضغطة «فعّل البوصلة»
    } else {
      try {
        _sub = FlutterCompass.events?.listen((e) {
          final h = e.heading;
          if (h == null) {
            if (mounted) setState(() => noSensor = true);
          } else {
            _update(h);
          }
        }, onError: (_) {
          if (mounted) setState(() => noSensor = true);
        });
        if (FlutterCompass.events == null) noSensor = true;
      } catch (_) {
        noSensor = true;
      }
    }
  }

  void _startWeb() {
    web = _Web.waiting;
    compassStart(_update);
    // الكمبيوتر لا يرسل اتجاهاً: نعرض الزاوية الثابتة
    _timeout = Timer(const Duration(seconds: 3), () {
      if (mounted && heading == null) {
        setState(() => web = compassNeedsPermission() && web != _Web.none ? _Web.needsPermission : _Web.none);
      }
    });
  }

  Future<void> _askPermission() async {
    final ok = await compassRequest(); // أول سطر في الضغطة (شرط سفاري)
    if (!mounted) return;
    if (ok) {
      setState(() {
        _timeout?.cancel();
        _startWeb();
        _timeout?.cancel();
        _timeout = Timer(const Duration(seconds: 3), () {
          if (mounted && heading == null) setState(() => web = _Web.none);
        });
      });
    } else {
      setState(() => web = _Web.none);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('لم يُسمح بالبوصلة. يمكنك السماح بها من إعدادات سفاري.'))));
    }
  }

  /// تنعيم الاتجاه حتى لا يرتجف السهم (مع مراعاة الانتقال بين ٣٥٩ و٠).
  void _update(double h) {
    if (!mounted) return;
    setState(() {
      if (heading == null) {
        heading = h;
      } else {
        final d = ((h - heading! + 540) % 360) - 180;
        heading = (heading! + d * 0.25 + 360) % 360;
      }
      if (kIsWeb) web = _Web.live;
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _timeout?.cancel();
    if (kIsWeb) compassStop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final lat = prefs.getDouble(PKey.lat), lng = prefs.getDouble(PKey.lng);
    return Scaffold(
      appBar: AppBar(
          title: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.explore_outlined),
        const SizedBox(width: 8),
        Text(tr('اتجاه القبلة')),
      ])),
      body: lat == null || lng == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.location_on_outlined, size: 48, color: cs.primary),
                  const SizedBox(height: 12),
                  Text(tr('نحتاج موقعك لنحسب اتجاه القبلة.'), textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () async {
                      if (await pickPrayerLocation(context, prefs) && mounted) setState(() {});
                    },
                    icon: const Icon(Icons.my_location),
                    label: Text(tr('حدد موقعك')),
                  ),
                ]),
              ),
            )
          : _body(context, lat, lng),
    );
  }

  Widget _body(BuildContext context, double lat, double lng) {
    final cs = Theme.of(context).colorScheme;
    final bearing = Qibla(Coordinates(lat, lng)).direction;
    final km = QiblaScreen.distanceKm(lat, lng).round();
    final info = Column(mainAxisSize: MainAxisSize.min, children: [
      Text(trf('{0}° من الشمال باتجاه عقارب الساعة', [arNum(bearing.round())]),
          textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 4),
      Text(trf('{0} · تبعد عن مكة المكرمة {1} كم', [tr(prefs.getString(PKey.city) ?? 'موقعي الحالي'), arNum(km)]),
          textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
      TextButton.icon(
        onPressed: () async {
          if (await pickPrayerLocation(context, prefs) && mounted) setState(() {});
        },
        icon: const Icon(Icons.edit_location_alt_outlined, size: 18),
        label: Text(tr('تغيير الموقع')),
      ),
    ]);

    Widget content;
    if (kIsWeb && web == _Web.needsPermission) {
      content = Column(children: [
        _Dial(north: 0, qibla: bearing, aligned: false),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _askPermission,
          icon: const Icon(Icons.explore),
          label: Text(tr('فعّل البوصلة')),
        ),
        const SizedBox(height: 12),
        info,
      ]);
    } else if (heading != null) {
      final h = heading!;
      final diff = ((bearing - h) % 360 + 360) % 360;
      final aligned = diff < 5 || diff > 355;
      content = Column(children: [
        Text(
          aligned ? tr('أنت متجه إلى القبلة') : tr('أدر الجوال حتى يشير السهم إلى الأعلى'),
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w700, color: aligned ? cs.primary : cs.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        _Dial(north: -h, qibla: bearing - h, aligned: aligned),
        const SizedBox(height: 16),
        info,
        const SizedBox(height: 8),
        Text(tr('ضع الجوال مستوياً، وابتعد عن المعادن والمغناطيس.'),
            textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
      ]);
    } else if ((kIsWeb && web == _Web.waiting) || (!kIsWeb && !noSensor)) {
      content = const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
    } else {
      content = _static(context, bearing, info);
    }
    return PageColumn(children: [Panel(child: content)]);
  }

  Widget _static(BuildContext context, double bearing, Widget info) {
    final cs = Theme.of(context).colorScheme;
    return Column(children: [
      _Dial(north: 0, qibla: bearing, aligned: false),
      const SizedBox(height: 16),
      info,
      const SizedBox(height: 8),
      Text(tr('هذا الجهاز لا يعطي اتجاهه. وجّه حرف الشمال (N) نحو الشمال الحقيقي، فيشير السهم إلى القبلة. البوصلة الحية تعمل على الجوال.'),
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

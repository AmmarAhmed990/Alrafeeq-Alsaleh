import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// رسم شاشة البداية «حلقة الختمة»: ثلاثون نجمة بعدد أجزاء القرآن تجتمع في حلقة، ويظهر الاسم داخلها،
/// ثم تتسع الحلقة وتفتح التطبيق. نفس الرسم والتوقيت في tools/splash.html (الويب).
const splashEnd = 3.5; // نهاية الحركة بالثواني
const splashOpen = 0.75; // مدة اتساع الحلقة

double splashPart(double t, double start, double length) => ((t - start) / length).clamp(0.0, 1.0);
double splashOut(double x) => 1 - math.pow(1 - x, 3).toDouble();
double _io(double x) => x < .5 ? 4 * x * x * x : 1 - math.pow(2 - 2 * x, 3) / 2;
double _back(double x) => 1 + 2.7 * math.pow(x - 1, 3) + 1.7 * math.pow(x - 1, 2);

/// نصف قطر الحلقة، ومركزها عند ٤٥٪ من ارتفاع الشاشة.
double splashRadius(Size s) => math.min(math.min(s.width * .43, s.height * .3), 210);

const _bg = Color(0xFF061611);
const _ink = Color(0xFFF3EAD3);
const _gold = Color(0xFFD9B56A);
const _green = Color(0xFF2D6A4F);

class _Star {
  final double x, y, s, tw, bend;
  const _Star(this.x, this.y, this.s, this.tw, this.bend);
}

// مواقع البداية موزعة في السماء، بنسب من الشاشة: ٣٠ نجمة للحلقة و٥ لنقاط الاسم
final List<_Star> _stars = () {
  var seed = 7;
  double rnd() => (seed = seed * 16807 % 2147483647) / 2147483647;
  return List.generate(35, (i) {
    final y = (i + rnd() * .8) / 35 * 1.02 - .01;
    final s = .35 + rnd() * .4, tw = rnd() * 6, bend = (rnd() - .5) * .9;
    return _Star(((i * .618) % 1) * 1.04 - .02, y, s, tw, bend);
  });
}();

class SplashPainter extends CustomPainter {
  /// اللحظة بالثواني، و[hold] مدة انتظار التطبيق بعد اكتمال الحركة (تومض فيها النجوم).
  final double t, hold;
  const SplashPainter(this.t, this.hold);

  // نقاط: الفاء، الياء، القاف
  static const _dots = [Offset(420, -78), Offset(397, 36), Offset(372, 36), Offset(350.5, -58), Offset(325.5, -58)];
  static final Path _word = _parse(_data);

  static double _when(int i) => i < 30 ? .45 + i * .028 : 1.75 + (i - 30) * .1;

  static (Offset, double) _at(int i, double t, Size z, Offset c, double r, double k) {
    final s = _stars[i], p = _io(splashPart(t, _when(i), i < 30 ? .95 : .7));
    final Offset to;
    if (i < 30) {
      final q = -math.pi / 2 - i / 30 * math.pi * 2 - .5 * (1 - splashOut(splashPart(t, .5, 2)));
      to = c + Offset(math.cos(q) * r, math.sin(q) * r);
    } else {
      final d = _dots[i - 30];
      to = c + Offset((d.dx - 272.5) * k, d.dy * k - r * .02);
    }
    final from = Offset(s.x * z.width, s.y * z.height - t * 5), d = to - from;
    final b = math.sin(p * math.pi) * s.bend * .45;
    return (from + d * p + Offset(-d.dy, d.dx) * b, p);
  }

  static void _star(Canvas canvas, Offset c, double r, double turn, double a) {
    if (a <= 0 || r <= 0) return;
    final p = Path();
    for (var i = 0; i < 16; i++) {
      final q = i * math.pi / 8 + turn, m = i.isOdd ? r * .765 : r;
      final x = c.dx + math.cos(q) * m, y = c.dy + math.sin(q) * m;
      i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
    }
    canvas.drawPath(p..close(), Paint()..color = _gold.withOpacity(a.clamp(0.0, 1.0)));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * .45), r = splashRadius(size), k = r * 1.56 / 545;
    final screen = Offset.zero & size;
    final gone = _io(splashPart(t, splashEnd, splashOpen)), fade = 1 - splashPart(t, splashEnd, .25);
    final grow = 1 + gone * (math.sqrt(size.width * size.width + size.height * size.height) / r * .62);

    // الحلقة تتسع وتفتح التطبيق
    if (gone > 0) {
      final hole = r * (grow - 1) * 1.02 + r * math.min(1, gone * 4) * .98;
      canvas.clipPath(Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(screen.inflate(hole * 2))
        ..addOval(Rect.fromCircle(center: c, radius: hole)));
    }
    canvas.drawRect(screen, Paint()..color = _bg);

    // ضوء الفجر يصعد من الأسفل
    final dawn = splashOut(splashPart(t, .2, 2.8));
    canvas.drawRect(
      screen,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(c.dx, size.height * 1.12),
          size.height * (.45 + .3 * dawn),
          [_gold.withOpacity(.34 * dawn), _green.withOpacity(.3 * dawn), _bg.withOpacity(0)],
          const [0, .45, 1],
        ),
    );
    // توهج داخل الحلقة لحظة اكتمالها
    final lit = splashPart(t, 2.05, .35) * (1 - .65 * splashPart(t, 2.4, .9));
    if (lit > 0) {
      canvas.drawRect(
        screen,
        Paint()
          ..shader = ui.Gradient.radial(
            c,
            r * 1.5,
            [_gold.withOpacity(.05 * lit), _gold.withOpacity(.28 * lit), _gold.withOpacity(0)],
            const [0, .66, 1],
          ),
      );
    }
    // خيط الختمة يصل النجوم من اليمين إلى اليسار
    final line = _io(splashPart(t, 1.35, .8));
    if (line > 0 && gone < 1) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r * grow),
        -math.pi / 2,
        -line * math.pi * 2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = _gold.withOpacity(.6 * (1 - gone)),
      );
    }
    // الاسم بلا نقاط
    final ink = splashOut(splashPart(t, 1.45, .7)) * fade;
    if (ink > 0) {
      canvas.save();
      canvas.translate(c.dx, c.dy - r * .02);
      canvas.scale(k);
      canvas.translate(-272.5, 0);
      canvas.drawPath(_word, Paint()..color = _ink.withOpacity(ink));
      canvas.restore();
    }

    final dim = .5 * math.min(1, hold);
    for (var i = 0; i < 35; i++) {
      final s = _stars[i], ring = i < 30;
      final (o, p) = _at(i, t, size, c, r, k);
      final full = ring ? math.max(3.4, r * .03) : 11.5 * k;
      final land = _back(splashPart(t, _when(i) + (ring ? .75 : .5), .4));
      final m = full * (s.s + (1 - s.s) * (p > .8 ? land : 0));
      final tw = .5 + .3 * math.sin(t * 4 + s.tw);
      final a = (tw + (1 - tw) * p) *
          splashOut(splashPart(t, i * .008, .5)) *
          (1 - dim * (.5 + .5 * math.sin(hold * 3 + s.tw)));
      if (p > 0 && p < 1) {
        for (var j = 1; j < 9; j++) {
          _star(canvas, _at(i, t - j * .022, size, c, r, k).$1, m * (1 - j / 10), 0, .28 * (1 - j / 9));
        }
      }
      if (ring) {
        // ومضة تمر على الحلقة مع الخيط
        final w = p == 1 ? math.max(0.0, 1 - (t - 1.35 - .8 * (.2 + i / 30 * .6) - .06).abs() / .2) : 0.0;
        _star(canvas, c + (o - c) * grow, m * (1 + .5 * w) * (1 + gone * 2), p * math.pi / 2, a * (1 - gone));
      } else {
        _star(canvas, o, m, p * math.pi / 2, a * fade);
      }
    }
  }

  @override
  bool shouldRepaint(SplashPainter o) => o.t != t || o.hold != hold;

  /// يحوّل مسار SVG (الأوامر المطلقة M وL وQ وZ فقط) إلى Path.
  static Path _parse(String d) {
    final p = Path();
    for (final m in RegExp(r'([MLQZ])([^MLQZ]*)').allMatches(d)) {
      final args = m[2]!.trim();
      final v = args.isEmpty ? const <double>[] : args.split(' ').map(double.parse).toList();
      switch (m[1]) {
        case 'M':
          p.moveTo(v[0], v[1]);
        case 'L':
          p.lineTo(v[0], v[1]);
        case 'Q':
          p.quadraticBezierTo(v[0], v[1], v[2], v[3]);
        case 'Z':
          p.close();
      }
    }
    return p;
  }

  // حروف «الرفيق الصالح» بلا نقاط، من خط Jomhuria (رخصة OFL)
  static const _data =
    'M52.6 20.8L52.6 11.8Q47.5 14.2 42.2 14.2Q38.8 14.2 36 13Q33.2 11.8 31.7 10Q30.2 8.2 29.2 6'
    'Q28.1 3.8 27.8 2Q27.5 0.3 27.5 -1.1Q27.5 -6.5 29.2 -10.7Q30.9 -14.9 33.6 -17.6Q36.3 -20.2 40.1 -22.1'
    'Q44 -24 47.6 -24.9Q51.2 -25.8 55.4 -26.2Q54.5 -22.3 54.5 -18.7Q54.4 -15.2 55.3 -11.7'
    'Q56.2 -8.2 58.1 -5.7Q60.1 -3.1 63.7 -1.6Q67.3 0 72.3 0L83.3 0L83.3 -21.8L65.6 -21.8'
    'Q60.4 -21.9 61.3 -26.7L63.9 -26.8L68.1 -39.8L58.9 -39.8Q49.5 -39.8 42 -43Q40.2 -43.6 36.8 -45.3'
    'Q33.4 -47 31.4 -47.8Q29.1 -48.8 26.7 -48.8Q20.1 -48.8 14.6 -38.2Q14.4 -38 14.3 -37.9'
    'Q13.3 -35.9 13.3 -33.6Q13.4 -31.3 14.5 -29.4L16.4 -26L20.3 -28.8Q20.3 -28.8 19.7 -30.1'
    'Q18.6 -33.6 22.9 -34.4Q23.9 -34.6 25.2 -34.6Q27.3 -34.6 30.8 -33.5Q34.2 -32.3 36.6 -31.1L39 -30'
    'Q38.2 -29.9 37 -29.6Q35.9 -29.4 32.4 -28.3Q28.9 -27.2 25.7 -25.8Q22.6 -24.4 18.7 -21.8'
    'Q14.8 -19.2 12.1 -16.1Q9.3 -12.9 7.4 -8.3Q5.5 -3.6 5.5 1.7Q5.5 5.5 6.4 9Q7.2 12.4 9.3 15.8'
    'Q11.3 19.1 14.3 21.5Q17.4 23.9 22.1 25.4Q26.8 26.9 32.5 26.9Q44.4 26.9 52.6 20.8ZM76.3 0L87.8 0'
    'Q93.2 0 97.2 -3.9Q101 -7.8 101 -13.3L101 -46.2L106.2 -49.8L100.8 -68.1L85.3 -55'
    'Q82.2 -52.4 83.5 -48.4L90.8 -26.4Q91.5 -24.1 90.7 -23Q89.8 -21.8 86.8 -21.8L76.3 -21.8ZM131.2 0'
    'L145.6 0L145.6 -21.8L134.6 -21.8Q133.3 -21.8 132.8 -23.2Q132.7 -23.6 132.7 -23.9L132.8 -68.1'
    'L116.1 -55.2L116.1 -15.1Q116.1 -8.8 120.5 -4.4Q124.9 0 131.2 0ZM144.9 0Q149.4 0 152.9 -2.7'
    'Q156.4 -5.5 157.7 -9.7Q158.8 -5.5 162.4 -2.7Q165.9 0 170.4 0L186.3 0Q191.2 0 194.6 -1.1'
    'Q198 -2.2 199.9 -4.2Q201.9 -6.2 203.3 -9.4Q203.6 -8.7 203.9 -7.8Q204.2 -7 205.3 -5.5'
    'Q206.3 -4 207.7 -2.8Q209.1 -1.7 211.3 -0.8Q213.7 0 216.4 0L225 0L225 -21.8L206.9 -21.8'
    'Q207.4 -24.2 207.6 -26.4Q207.7 -28.6 207.6 -30.8Q207.4 -33.1 206.6 -34.9Q205.8 -36.7 204.6 -38.1'
    'Q203.2 -39.5 201.1 -40.4Q198.8 -41.1 195.9 -41.1Q192.1 -41.1 187.8 -39.1Q183.6 -37.1 180.1 -34.3'
    'Q176.5 -31.5 173.3 -28.7Q170.2 -25.9 167.6 -23.9Q165.1 -21.9 163.7 -21.9Q162.6 -21.9 161.9 -22.5'
    'Q161.3 -23.1 161.3 -23.9L161.3 -29.8L154 -29.8L154 -23.9Q154 -23 153.2 -22.4Q152.5 -21.8 150.8 -21.8'
    'L138.6 -21.8L138.6 0ZM188.8 -31.4Q190.6 -31.4 192.1 -30.4Q193.6 -29.4 194.4 -28'
    'Q195.2 -26.6 195.8 -25.2Q196.4 -23.8 196.7 -22.8L196.9 -21.8L174.2 -21.8Q174.6 -22.2 175.2 -22.9'
    'Q175.9 -23.5 177.7 -25.1Q179.6 -26.8 181.3 -28.1Q183 -29.4 185.1 -30.4Q187.2 -31.4 188.8 -31.4Z'
    'M218 0L229.4 0Q234.9 0 238.8 -3.9Q242.7 -7.8 242.7 -13.3L242.7 -46.2L247.8 -49.8L242.5 -68.1L227 -55'
    'Q223.8 -52.4 225.2 -48.4L232.4 -26.4Q233.2 -24.1 232.3 -23Q231.4 -21.8 228.4 -21.8L218 -21.8Z'
    'M259.3 0L270.9 -8.8L271.9 -46.7L276.1 -49.8L270.9 -68.1L259.4 -58.7Q257.6 -57.1 256.6 -54.8'
    'Q255.6 -52.5 255.8 -50.1ZM331.2 28.7Q335.5 28.7 339.1 27.9Q342.6 27.1 345.1 25.8'
    'Q347.6 24.4 349.4 22.6Q351.4 20.8 352.4 18.9Q353.6 17.1 354.2 15.1Q354.9 13.1 355.2 11.5'
    'Q355.4 9.9 355.4 8.5L355.4 0L374.1 0L374.1 -21.8L355.4 -21.8Q354.9 -29.7 350.1 -34.7'
    'Q345.3 -39.8 338.4 -39.8Q330.9 -39.8 327.5 -35.8Q324.1 -31.9 324.1 -25.4L324.1 -11.4'
    'Q324.1 -6.5 327.9 -3.2Q330.9 -0.5 335.1 -0.5L346.5 -0.5Q346.1 0.9 345.1 2.1Q344.1 3.3 342.3 4.3'
    'Q340.5 5.4 337.4 6Q334.3 6.6 330.2 6.6Q327.1 6.6 324.4 6Q321.7 5.4 319.4 3.9Q317.1 2.5 315.9 0.2'
    'Q314.7 -1.9 315.1 -5.5Q315.4 -9 317.6 -13.4L309.4 -13.4Q307.6 -10.2 306.4 -6.8Q305.2 -3.2 304.8 0.3'
    'Q304.4 3.8 304.8 7.3Q305.2 10.8 306.4 13.9Q307.6 17.1 309.8 19.8Q311.9 22.5 314.9 24.5'
    'Q317.9 26.4 322.1 27.6Q326.2 28.7 331.2 28.7ZM330.4 -25.8Q330.4 -30.2 334.5 -30.2'
    'Q335.8 -30.2 337.3 -29.3Q338.9 -28.4 340.3 -27.2Q341.7 -26 342.9 -24.8Q344.1 -23.6 344.9 -22.7'
    'L345.6 -21.8L335.1 -21.8Q333.5 -21.8 332 -22.8Q330.4 -23.8 330.4 -25.8ZM377.6 0Q382.1 0 385.6 -2.8'
    'Q389.1 -5.5 390.4 -9.8Q391.6 -5.5 395.1 -2.8Q398.6 0 403.1 0L409.3 0L409.3 -21.8L393.6 -21.8'
    'Q392.4 -21.8 391.9 -23.2Q391.9 -23.6 391.9 -23.9L391.8 -29.8L384.5 -29.8L384.5 -23.9'
    'Q384.5 -23 383.8 -22.4Q383 -21.8 381.4 -21.8L367.1 -21.8L367.1 0ZM412.1 -45.2'
    'Q412.1 -49.6 416.1 -49.6Q418.1 -49.6 420.9 -47.5Q423.6 -45.4 425.4 -43.3L427.2 -41.2L416.9 -41.2'
    'Q415.1 -41.2 413.6 -42.2Q412.1 -43.2 412.1 -45.2ZM402.2 0L425.4 0Q428 0 430.1 -0.9'
    'Q432.1 -1.8 433.4 -3.1Q434.7 -4.5 435.6 -6.3Q436.4 -8.1 436.8 -9.9Q437.1 -11.7 437.1 -13.4'
    'L437.1 -39.5Q437.1 -48 432.3 -53.6Q427.4 -59.1 420.1 -59.1Q412.6 -59.1 409.2 -55.2'
    'Q405.8 -51.3 405.8 -44.9L405.8 -33.7Q405.8 -30.1 408.2 -27.6Q410.8 -25.1 414.3 -25.1L426.7 -25.1'
    'Q427.4 -25.1 427.9 -24.6Q428.4 -24.1 428.4 -23.4Q428.4 -22.8 427.9 -22.3Q427.4 -21.8 426.7 -21.8'
    'L402.2 -21.8ZM472.8 -4Q472.9 -3.9 473.1 -3.6Q473.4 -3.3 474.3 -2.6Q475.1 -1.9 476.1 -1.4'
    'Q477.1 -0.8 478.6 -0.4Q480.1 0 481.6 0L488.6 0L488.6 -21.8L472.9 -21.8Q471.8 -21.8 470.6 -22.2'
    'Q469.4 -22.6 468.4 -23.1Q467.2 -23.8 466.1 -24.6Q464.9 -25.4 463.9 -26.2Q462.9 -27.1 462 -28'
    'Q461.1 -28.9 460.3 -29.6Q459.6 -30.4 459 -31.1Q458.4 -31.6 458.1 -32L457.9 -32.4L448.7 -17.2'
    'Q448.7 -17.2 453.1 -13.9Q463.6 -6 463.6 -1.9Q463.6 0.6 460.1 3.4Q456.6 6.3 451.7 8.7'
    'Q446.8 11.1 441.9 13.2Q437 15.2 433.6 16.4L430.1 17.5L430.1 20.3Q430.1 20.3 442.1 24.4'
    'Q454.7 28.4 458.1 28.4Q461.5 28.4 464.5 24.9Q467.6 21.5 469.4 16.4Q471.2 11.3 472.1 5.8'
    'Q473.1 0.3 472.8 -4ZM481.5 0L492.9 0Q498.4 0 502.3 -3.9Q506.2 -7.8 506.2 -13.3L506.2 -46.2'
    'L511.3 -49.8L506 -68.1L490.5 -55Q487.4 -52.4 488.6 -48.4L495.9 -26.4Q496.6 -24.1 495.8 -23'
    'Q494.9 -21.8 491.9 -21.8L481.5 -21.8ZM522.8 0L534.5 -8.8L535.5 -46.7L539.6 -49.8L534.4 -68.1'
    'L523 -58.7Q521 -57.1 520.1 -54.8Q519.1 -52.5 519.3 -50.1Z';
}

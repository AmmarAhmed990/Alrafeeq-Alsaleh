import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';

import 'i18n.dart';
import 'download_bridge_stub.dart' if (dart.library.js_interop) 'download_bridge_web.dart';

/// خلفيات بطاقة المشاركة.
class _Style {
  final String name;
  final List<Color> bg;
  final Color text, accent;
  const _Style(this.name, this.bg, this.text, this.accent);
}

const _styles = [
  _Style('زمردي', [Color(0xFF07241B), Color(0xFF145A43)], Color(0xFFFBF7EE), Color(0xFFD9B45A)),
  _Style('ليلي', [Color(0xFF0A1630), Color(0xFF1F3B70)], Color(0xFFF4F1E8), Color(0xFFE0C077)),
  _Style('رملي', [Color(0xFFFAF3E3), Color(0xFFE8D6AE)], Color(0xFF1B4332), Color(0xFFA47A2C)),
  _Style('زهري', [Color(0xFFFBF1EE), Color(0xFFEBCFCB)], Color(0xFF4A2C2A), Color(0xFFB07A6E)),
  _Style('ضبابي', [Color(0xFFEEF2F1), Color(0xFFC9D6D3)], Color(0xFF233B3A), Color(0xFF6C8C87)),
];

/// يعرض معاينة صورة جميلة للآية أو الحديث، ويشاركها كصورة PNG (1080×1350).
/// [quran] = true للآية (خط المصحف وأقواس ﴿﴾)، وfalse للحديث.
Future<void> showShareCard(
  BuildContext context, {
  required String title,
  required String text,
  required String reference,
  required bool quran,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ShareDialog(title: title, text: text, reference: reference, quran: quran),
  );
}

class _ShareDialog extends StatefulWidget {
  final String title, text, reference;
  final bool quran;
  const _ShareDialog({required this.title, required this.text, required this.reference, required this.quran});

  @override
  State<_ShareDialog> createState() => _ShareDialogState();
}

class _ShareDialogState extends State<_ShareDialog> {
  final key = GlobalKey();
  int style = 0;
  bool busy = false;
  Uint8List? png; // الصورة جاهزة مسبقاً، فتبدأ المشاركة فور الضغط (شرط سفاري)

  @override
  void initState() {
    super.initState();
    _render();
  }

  void _render() {
    png = null;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.delayed(const Duration(milliseconds: 250)); // انتظار الخط
      if (!mounted) return;
      try {
        final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 3);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        if (mounted) setState(() => png = data!.buffer.asUint8List());
      } catch (_) {}
    });
  }

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  /// قائمة المشاركة في الجهاز: أي تطبيق، أو «حفظ الصورة».
  Future<void> _share() async {
    final bytes = png;
    if (bytes == null) return;
    setState(() => busy = true);
    try {
      final r = await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'image/png', name: 'alrafeeq.png')],
      )); // الصورة وحدها، بلا نص أو رابط
      if (r.status == ShareResultStatus.unavailable && canDownload) {
        downloadPng(bytes, 'alrafeeq.png');
        _snack(tr('حُفظت الصورة'));
      }
    } catch (_) {
      if (canDownload && downloadPng(bytes, 'alrafeeq.png')) {
        _snack(tr('حُفظت الصورة'));
      } else {
        _snack(tr('تعذّرت المشاركة. حاول مرة أخرى.'));
      }
    }
    if (mounted) setState(() => busy = false);
  }

  void _save() {
    final bytes = png;
    if (bytes == null) return;
    _snack(downloadPng(bytes, 'alrafeeq.png') ? tr('حُفظت الصورة') : tr('تعذّر الحفظ. استخدم «مشاركة» ثم «حفظ الصورة».'));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          FittedBox(
            child: RepaintBoundary(
              key: key,
              child: _Card(
                style: _styles[style],
                title: widget.title,
                text: widget.text,
                reference: widget.reference,
                quran: widget.quran,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(spacing: 8, children: [
            for (var i = 0; i < _styles.length; i++)
              ChoiceChip(
                avatar: CircleAvatar(
                  radius: 9,
                  backgroundColor: _styles[i].bg.last,
                  child: CircleAvatar(radius: 4, backgroundColor: _styles[i].accent),
                ),
                label: Text(tr(_styles[i].name)),
                selected: style == i,
                onSelected: (_) {
                  setState(() => style = i);
                  _render();
                },
              ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('إغلاق'))),
            const Spacer(),
            if (canDownload) ...[
              OutlinedButton.icon(
                onPressed: png == null ? null : _save,
                icon: const Icon(Icons.download),
                label: Text(tr('حفظ')),
              ),
              const SizedBox(width: 8),
            ],
            FilledButton.icon(
              onPressed: busy || png == null ? null : _share,
              icon: busy || png == null
                  ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: cs.onPrimary))
                  : const Icon(Icons.ios_share),
              label: Text(tr('مشاركة')),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// تصميم البطاقة: ٣٦٠×٤٥٠ (تُصدَّر ×٣ = ١٠٨٠×١٣٥٠، مقاس منشورات إنستقرام وحالات واتساب).
class _Card extends StatelessWidget {
  final _Style style;
  final String title, text, reference;
  final bool quran;
  const _Card({required this.style, required this.title, required this.text, required this.reference, required this.quran});

  @override
  Widget build(BuildContext context) {
    final len = text.length;
    final size = quran
        ? (len < 50 ? 27.0 : len < 100 ? 23.0 : len < 170 ? 19.5 : 16.5)
        : (len < 50 ? 24.0 : len < 100 ? 20.0 : len < 170 ? 17.5 : 15.0);
    final body = quran
        ? GoogleFonts.amiriQuran(fontSize: size, height: 2.1, color: style.text)
        : GoogleFonts.amiri(fontSize: size, height: 1.9, color: style.text, fontWeight: FontWeight.w700);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        width: 360,
        height: 450,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: style.bg,
          ),
        ),
        child: Stack(children: [
          // ضوء خفيف في الأعلى
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.7),
                  radius: 0.9,
                  colors: [style.accent.withOpacity(0.18), Colors.transparent],
                ),
              ),
            ),
          ),
          // إطار مزدوج ذهبي
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: style.accent.withOpacity(0.85), width: 1.4),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: style.accent.withOpacity(0.35), width: 0.8),
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(34, 34, 34, 26),
            child: Column(children: [
              Text('۞', style: TextStyle(fontSize: 22, color: style.accent)),
              const SizedBox(height: 2),
              Text(title,
                  style: GoogleFonts.amiri(fontSize: 15, fontWeight: FontWeight.w700, color: style.accent)),
              Expanded(
                child: Center(
                  child: Text(
                    quran
                        ? '﴿$text﴾'
                        : text.contains('«')
                            ? text // نص الحديث كاملاً مع الراوي، والأقواس داخله
                            : '«$text»',
                    textAlign: TextAlign.center,
                    style: body,
                  ),
                ),
              ),
              Text(reference,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.amiri(fontSize: 13.5, color: style.accent, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
            ]),
          ),
        ]),
      ),
    );
  }
}

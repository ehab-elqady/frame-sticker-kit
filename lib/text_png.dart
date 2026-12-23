import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'text_overlay.dart';

/// طبقة النصوص كصورة PNG شفافة بمقاس الإخراج — **مصدر واحد** للرسم:
/// المعاينة بتعرض نفس الصورة، وffmpeg بيركّبها بـoverlay على الفيديو/الصورة.
/// فمفيش drawtext ولا رسترة تانية، والفرق بين المعاينة والناتج = صفر.
class TextOverlay {
  /// نفس الخط المستخدم في الستيكر (Cairo مضمّن في pubspec).
  static const fontFamily = 'Cairo';

  static const int outSize = 512;

  static TextPainter _painter(StickerText t, double size, {bool stroke = false}) {
    final fs = (t.size * size).clamp(4.0, size);
    final style = TextStyle(
      fontFamily: fontFamily,
      fontWeight: FontWeight.w900,
      fontSize: fs,
      height: 1.1,
      foreground: stroke
          ? (Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = (fs / 7).clamp(1.0, 8.0)
            ..color = const Color(0xFF000000))
          : null,
      color: stroke ? null : t.color,
    );
    return TextPainter(
      text: TextSpan(text: t.text, style: style),
      textDirection: t.isArabic ? TextDirection.rtl : TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout();
  }

  /// بيرسم النصوص على canvas بمقاس [size] — الحجم والموضع نسبة من المقاس،
  /// فالشكل واحد على أي مقاس (معاينة أو ٥١٢).
  static void paint(Canvas canvas, Size size, List<StickerText> texts) {
    for (final t in texts) {
      if (t.text.trim().isEmpty) continue;
      final fill = _painter(t, size.width);
      // النص بيتوسّط على الموضع، بس ما يخرجش بره الستيكر: المواضع الطرفية
      // (٠.٨٢) مع نص طويل كانت بتقص الكلمة على الحرف.
      final rawX = t.pos.dx * size.width - fill.width / 2;
      final rawY = t.pos.dy * size.height - fill.height / 2;
      final offset = Offset(
        rawX.clamp(0.0, math.max(0.0, size.width - fill.width)),
        rawY.clamp(0.0, math.max(0.0, size.height - fill.height)),
      );
      if (t.outline) {
        _painter(t, size.width, stroke: true).paint(canvas, offset);
      }
      fill.paint(canvas, offset);
    }
  }

  /// صورة شفافة [size]×[size] بالنصوص، وممكن عليها طبقة زيادة ([extra]) —
  /// الشعار بيرسم من هنا عشان يبقى في **نفس** الصورة اللي ffmpeg بيركّبها.
  static Future<ui.Image?> image(
    List<StickerText> texts, {
    int w = outSize,
    int h = outSize,
    void Function(Canvas canvas, Size size)? extra,
  }) async {
    final real = texts.where((t) => t.text.trim().isNotEmpty).toList();
    if (real.isEmpty && extra == null) return null;
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    final size = Size(w.toDouble(), h.toDouble());
    paint(canvas, size, real);
    extra?.call(canvas, size);
    return rec.endRecording().toImage(w, h);
  }

  /// نفس الصورة على القرص — ده اللي ffmpeg بيركّبه.
  static Future<String?> pngFile(
    List<StickerText> texts,
    String path, {
    int w = outSize,
    int h = outSize,
    void Function(Canvas canvas, Size size)? extra,
  }) async {
    final img = await image(texts, w: w, h: h, extra: extra);
    if (img == null) return null;
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return null;
    File(path).writeAsBytesSync(data.buffer.asUint8List());
    return path;
  }
}

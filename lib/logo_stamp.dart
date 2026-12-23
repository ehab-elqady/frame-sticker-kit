import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// الشعار: أيقونة التطبيق + كلمة «لقطة»، صغيرة، في **الركن المقابل** لموضع
/// النص الثابت (افتراضي: النص تحت يمين ⇒ الشعار فوق شمال).
class LogoStamp {
  LogoStamp._();

  static const label = 'لقطة';

  /// حجم الأيقونة كنسبة من عرض الستيكر.
  static const sizeRatio = 0.16;

  /// بعُد الأيقونة عن الحرف نفسه.
  static const inset = 0.06;

  static const _asset = 'assets/logo.png';

  /// الركن المقابل لأي موضع نص: انعكاس بسيط حوالين المنتصف.
  /// (٠.٨٢، ٠.٨٨) تحت يمين ⇒ (٠.١٨، ٠.١٢) فوق شمال.
  static Offset cornerFor(Offset fixedTextPos) =>
      Offset(1 - fixedTextPos.dx, 1 - fixedTextPos.dy);

  /// بيحمّل الأيقونة مرة واحدة.
  static Future<ui.Image?> loadIcon() async {
    try {
      final data = await rootBundle.load(_asset);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      return frame.image;
    } catch (_) {
      return null; // مفيش شعار = الستيكر بيتعمل عادي من غيره
    }
  }

  /// بيرسم الشعار جوه [size] عند [corner] (نسبة من المقاس).
  static void paint(
    Canvas canvas,
    Size size, {
    required ui.Image icon,
    required Offset corner,
  }) {
    final side = size.width * sizeRatio;
    final pad = size.width * inset;
    // الركن بيدل على الجهة: لو فوق شمال، الأيقونة بتترص من الحرف بمسافة.
    final left = corner.dx < 0.5 ? pad : size.width - side - pad;
    final top = corner.dy < 0.5 ? pad : size.height - side - pad;

    final dst = Rect.fromLTWH(left, top, side, side);
    final src = Rect.fromLTWH(
      0,
      0,
      icon.width.toDouble(),
      icon.height.toDouble(),
    );
    canvas.drawImageRect(
      icon,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );

    // الكلمة تحت الأيقونة، بحجم صغير وحد أسود عشان تتقرا على أي خلفية.
    final fs = side * 0.42;
    final style = TextStyle(
      fontFamily: 'Cairo',
      fontWeight: FontWeight.w700,
      fontSize: fs,
      height: 1.0,
      foreground: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (fs / 7).clamp(1.0, 6.0)
        ..color = const Color(0xFF000000),
    );
    final fillStyle = TextStyle(
      fontFamily: 'Cairo',
      fontWeight: FontWeight.w700,
      fontSize: fs,
      height: 1.0,
      color: const Color(0xFFFFFFFF),
    );
    final painter = TextPainter(
      text: TextSpan(text: label, style: fillStyle),
      textDirection: TextDirection.rtl,
    )..layout();
    final lx = left + (side - painter.width) / 2;
    final ly = corner.dy < 0.5 ? top + side + fs * 0.05 : top - painter.height - fs * 0.05;
    final outline = TextPainter(
      text: TextSpan(text: label, style: style),
      textDirection: TextDirection.rtl,
    )..layout();
    outline.paint(canvas, Offset(lx, ly));
    painter.paint(canvas, Offset(lx, ly));
  }
}

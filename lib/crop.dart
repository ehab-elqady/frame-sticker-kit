import 'dart:math' as math;

/// مستطيل القص بالبكسل على الفيديو الأصلي.
/// بيتحسب مرة واحدة من هندسة المعاينة، ونفس القيمة دي هي اللي ffmpeg بيقص بيها —
/// فمفيش نسختين من المعادلة.
class CropRect {
  const CropRect({required this.x, required this.y, required this.size});

  /// كلها بكسل على أبعاد الفيديو.
  final int x;
  final int y;
  final int size;

  factory CropRect.fromDisplay({
    required double left,
    required double top,
    required double side,
    required double displayWidth,
    required double displayHeight,
    required int videoWidth,
    required int videoHeight,
  }) {
    final dw = displayWidth <= 0 ? 1.0 : displayWidth;
    final dh = displayHeight <= 0 ? 1.0 : displayHeight;
    final shortest = math.min(videoWidth, videoHeight);
    final byWidth = (side / dw * videoWidth);
    final byHeight = (side / dh * videoHeight);
    var s = math.min(byWidth, byHeight).round();
    if (s < 2) s = 2;
    if (s > shortest) s = shortest;
    var px = (left / dw * videoWidth).round();
    var py = (top / dh * videoHeight).round();
    px = px.clamp(0, videoWidth - s);
    py = py.clamp(0, videoHeight - s);
    return CropRect(x: px, y: py, size: s);
  }

  ({int x, int y, int w, int h}) toPixels(int videoWidth, int videoHeight) =>
      (x: x, y: y, w: size, h: size);

  CropBox get box => CropBox(x: x, y: y, w: size, h: size);

  @override
  String toString() => 'CropRect($x,$y,${size}x$size)';
}

/// مستطيل قص **حر** بإحداثيات المصدر — ممكن يخرج بره الفيديو،
/// والمساحة الزيادة بتتحوّل حشو شفاف في التصدير.
class CropBox {
  const CropBox({required this.x, required this.y, required this.w, required this.h});

  final int x, y, w, h;

  /// الحشو المطلوب حوالين المصدر عشان المستطيل يبقى جواه.
  ({int left, int top, int right, int bottom}) padding(int srcW, int srcH) => (
        left: math.max(0, -x),
        top: math.max(0, -y),
        right: math.max(0, x + w - srcW),
        bottom: math.max(0, y + h - srcH),
      );

  @override
  String toString() => 'CropBox($x,$y,${w}x$h)';
}

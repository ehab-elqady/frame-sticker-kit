import 'dart:math' as math;

/// مستطيل القص بوحدات نسبية (٠..١) من أبعاد الفيديو الأصلي.
/// نفس القيمة دي هي اللي بترسم المعاينة وبتتقص بيها على الملف — مصدر واحد للحقيقة.
class CropRect {
  const CropRect({required this.x, required this.y, required this.size});

  final double x;
  final double y;
  final double size;

  /// من مساحة المعاينة (بكسل) لمساحة الفيديو النسبية.
  factory CropRect.fromDisplay({
    required double left,
    required double top,
    required double side,
    required double displayWidth,
    required double displayHeight,
  }) {
    final w = displayWidth <= 0 ? 1.0 : displayWidth;
    final h = displayHeight <= 0 ? 1.0 : displayHeight;
    final s = (side / w).clamp(0.0, 1.0);
    return CropRect(
      x: (left / w).clamp(0.0, 1.0 - s),
      y: (top / h).clamp(0.0, 1.0 - s),
      size: s,
    );
  }

  /// بكسل على الفيديو الأصلي.
  /// x وsize منسوبين لعرض الفيديو، وy منسوب لطوله — نفس اللي بيحصل في المعاينة.
  ({int x, int y, int w, int h}) toPixels(int videoWidth, int videoHeight) {
    final shortest = math.min(videoWidth, videoHeight);
    var s = (size * videoWidth).round();
    if (s < 2) s = 2;
    if (s > shortest) s = shortest;
    var px = (x * videoWidth).round();
    var py = (y * videoHeight).round();
    if (px < 0) px = 0;
    if (py < 0) py = 0;
    if (px > videoWidth - s) px = videoWidth - s;
    if (py > videoHeight - s) py = videoHeight - s;
    return (x: px, y: py, w: s, h: s);
  }

  @override
  String toString() => 'CropRect(x=${x.toStringAsFixed(3)}, y=${y.toStringAsFixed(3)}, size=${size.toStringAsFixed(3)})';
}

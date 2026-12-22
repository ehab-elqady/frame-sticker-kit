import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/crop.dart';

/// نفس معادلات شاشة التحرير: فيديو ١٢٨٠×٧٢٠ جوه مساحة ٣٦٠×٦٤٠.
({double dw, double dh, double left, double top, double side}) geom({
  required double boxW,
  required double boxH,
  required double cropSize,
  required double cx,
  required double cy,
  int vw = 1280,
  int vh = 720,
}) {
  final scale = (boxW / vw).clamp(0.0, boxH / vh);
  final dw = vw * scale, dh = vh * scale;
  final side = cropSize * (dw < dh ? dw : dh);
  final maxX = dw - side, maxY = dh - side;
  return (dw: dw, dh: dh, left: (maxX / 2) * (1 + cx), top: (maxY / 2) * (1 + cy), side: side);
}

void main() {
  test('المربع في النص يطلع مربع في نص الفيديو', () {
    final g = geom(boxW: 360, boxH: 640, cropSize: 1.0, cx: 0, cy: 0);
    final r = CropRect.fromDisplay(
        left: g.left, top: g.top, side: g.side, displayWidth: g.dw, displayHeight: g.dh);
    final px = r.toPixels(1280, 720);
    // أصغر ضلع هو ٧٢٠، فالمربع ٧٢٠×٧٢٠ في نص العرض
    expect(px.w, 720);
    expect(px.h, 720);
    expect(px.x, 280);
    expect(px.y, 0);
    print('CENTER ${px.x} ${px.y} ${px.w} ${px.h}');
  });

  test('المربع على الشمال فوق', () {
    final g = geom(boxW: 360, boxH: 640, cropSize: 0.5, cx: -1, cy: -1);
    final r = CropRect.fromDisplay(
        left: g.left, top: g.top, side: g.side, displayWidth: g.dw, displayHeight: g.dh);
    final px = r.toPixels(1280, 720);
    expect(px.x, 0);
    expect(px.y, 0);
    expect(px.w, 360);
    expect(px.h, 360);
    print('TOPLEFT ${px.x} ${px.y} ${px.w} ${px.h}');
  });

  test('مربع صغير على اليمين تحت', () {
    final g = geom(boxW: 360, boxH: 640, cropSize: 0.25, cx: 1, cy: 1);
    final r = CropRect.fromDisplay(
        left: g.left, top: g.top, side: g.side, displayWidth: g.dw, displayHeight: g.dh);
    final px = r.toPixels(1280, 720);
    expect(px.w, px.h);
    expect(px.x + px.w, lessThanOrEqualTo(1280));
    expect(px.y + px.h, lessThanOrEqualTo(720));
    print('SMALL ${px.x} ${px.y} ${px.w} ${px.h}');
  });

  test('المعاينة والملف من نفس التحويل', () {
    final g = geom(boxW: 400, boxH: 300, cropSize: 0.6, cx: 0.3, cy: -0.4);
    final r = CropRect.fromDisplay(
        left: g.left, top: g.top, side: g.side, displayWidth: g.dw, displayHeight: g.dh);
    // نسبة المربع من العرض في المعاينة لازم تساوي نسبته في البكسل
    final px = r.toPixels(1280, 720);
    expect((px.w / 1280 - r.size).abs(), lessThan(0.002));
  });
}

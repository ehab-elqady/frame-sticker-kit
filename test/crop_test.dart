import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/crop.dart';

({double dw, double dh, double left, double top, double side}) geom({
  required double boxW,
  required double boxH,
  required double cropSize,
  required double cx,
  required double cy,
  required int vw,
  required int vh,
}) {
  final scale = (boxW / vw).clamp(0.0, boxH / vh);
  final dw = vw * scale, dh = vh * scale;
  final side = cropSize * (dw < dh ? dw : dh);
  final maxX = dw - side, maxY = dh - side;
  return (dw: dw, dh: dh, left: (maxX / 2) * (1 + cx), top: (maxY / 2) * (1 + cy), side: side);
}

CropRect cropOf(double boxW, double boxH, double cropSize, double cx, double cy, int vw, int vh) {
  final g = geom(boxW: boxW, boxH: boxH, cropSize: cropSize, cx: cx, cy: cy, vw: vw, vh: vh);
  return CropRect.fromDisplay(
    left: g.left,
    top: g.top,
    side: g.side,
    displayWidth: g.dw,
    displayHeight: g.dh,
    videoWidth: vw,
    videoHeight: vh,
  );
}

void main() {
  test('فيديو رأسي ٧٢٠×١٢٨٠: المربع بيتحرك رأسيًا فعلًا', () {
    final top = cropOf(360, 520, 1.0, 0, -1, 720, 1280);
    final mid = cropOf(360, 520, 1.0, 0, 0, 720, 1280);
    final bottom = cropOf(360, 520, 1.0, 0, 1, 720, 1280);
    expect(top.y, 0);
    expect(mid.y, greaterThan(top.y));
    expect(bottom.y, greaterThan(mid.y));
    expect(bottom.y, 1280 - 720);
    expect(mid.size, 720);
  });

  test('مربع صغير في النص', () {
    final c = cropOf(360, 520, 0.5, 0, 0, 720, 1280);
    expect(c.size, 360);
    expect(c.y, greaterThan(0));
    expect(c.y + c.size, lessThanOrEqualTo(1280));
  });

  test('أفقي ١٢٨٠×٧٢٠: المربع بيتحرك أفقيًا', () {
    final left = cropOf(360, 300, 1.0, -1, 0, 1280, 720);
    final right = cropOf(360, 300, 1.0, 1, 0, 1280, 720);
    expect(left.x, 0);
    expect(right.x, 1280 - 720);
    expect(right.size, 720);
  });

  test('مربع ٤٨٠×٤٨٠ كامل', () {
    final c = cropOf(360, 360, 1.0, 0, 0, 480, 480);
    expect(c.x, 0);
    expect(c.y, 0);
    expect(c.size, 480);
  });

  test('التحويل لنفس البكسل', () {
    final c = cropOf(360, 520, 0.6, 0, 0.4, 720, 1280);
    final px = c.toPixels(720, 1280);
    expect(px.x, c.x);
    expect(px.y, c.y);
    expect(px.w, px.h);
  });
}

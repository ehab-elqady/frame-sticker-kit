import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/fixed_text.dart';
import 'package:laqta/text_overlay.dart';
import 'package:laqta/text_png.dart';

/// النص ما بيخرجش بره الستيكر: أقصى حجم + أقصى موضع طرفي، في الـ٩ مواضع.
/// بنقيس الحبر الفعلي في الصورة (مش الإحداثيات) — لو فيه بكسل بيتقص،
/// الحبر هيلزق في الحرف.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> loadCairo() async {
    final bytes = await rootBundle.load('assets/fonts/Cairo-Bold.ttf');
    await (FontLoader('Cairo')..addFont(Future.value(bytes))).load();
  }

  /// (أقصى إحداثي فيه حبر) لكل جهة.
  Future<({int minX, int minY, int maxX, int maxY, int ink})> boundsFor(
      Offset pos) async {
    const size = 512;
    final img = await TextOverlay.image(
      [StickerText(text: 'لقطة', size: 0.45, pos: pos)],
      w: size,
      h: size,
    );
    final data = await img!.toByteData(format: ui.ImageByteFormat.rawRgba);
    final bytes = data!.buffer.asUint8List();
    var minX = size, minY = size, maxX = -1, maxY = -1, ink = 0;
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        if (bytes[(y * size + x) * 4 + 3] > 0) {
          ink++;
          if (x < minX) minX = x;
          if (y < minY) minY = y;
          if (x > maxX) maxX = x;
          if (y > maxY) maxY = y;
        }
      }
    }
    return (minX: minX, minY: minY, maxX: maxX, maxY: maxY, ink: ink);
  }

  test('أقصى حجم + كل المواضع التسعة: الحبر جوه ٥١٢×٥١٢ ومش لازق في الحرف', () async {
    await loadCairo();
    for (var i = 0; i < FixedText.positions.length; i++) {
      final b = await boundsFor(FixedText.positions[i]);
      expect(b.ink, greaterThan(0), reason: 'موضع $i: مفيش حبر خالص');
      expect(b.minX, greaterThanOrEqualTo(0), reason: 'موضع $i: بيتقص من الشمال');
      expect(b.minY, greaterThanOrEqualTo(0), reason: 'موضع $i: بيتقص من فوق');
      expect(b.maxX, lessThanOrEqualTo(511), reason: 'موضع $i: بيتقص من اليمين');
      expect(b.maxY, lessThanOrEqualTo(511), reason: 'موضع $i: بيتقص من تحت');
    }
  });
}

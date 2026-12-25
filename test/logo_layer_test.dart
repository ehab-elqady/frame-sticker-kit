import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/logo_stamp.dart';
import 'package:laqta/text_overlay.dart';
import 'package:laqta/text_png.dart';

/// بند ٩: هل طبقة الشعار بتفشل في حالة من الحالات دي؟
void main() {
  const texts = [StickerText(text: 'ehab', size: 0.16, pos: Offset(0.5, 0.8))];

  test('بدون أيقونة: الطبقة null والستيكر بيتعمل من غير شعار (مش فشل)', () async {
    final img = await TextOverlay.image(texts, w: 512, h: 512);
    expect(img, isNotNull);
    expect(img!.width, 512);
  });

  test('بأيقونة محمّلة: الطبقة بترسم من غير رمية', () async {
    final icon = await _fakeIcon();
    final img = await TextOverlay.image(texts, w: 512, h: 512,
        extra: (c, s) => LogoStamp.paint(c, s, icon: icon, corner: const Offset(0.2, 0.1)));
    expect(img, isNotNull);
  });

  test('مقاس فردي ٥١٢×٥١١', () async {
    final icon = await _fakeIcon();
    final img = await TextOverlay.image(texts, w: 512, h: 511,
        extra: (c, s) => LogoStamp.paint(c, s, icon: icon, corner: const Offset(0.8, 0.9)));
    expect(img!.height, 511);
  });

  test('مقاس صفر: نسجّل اللي بيحصل بدل ما نفترض', () async {
    final icon = await _fakeIcon();
    Object? err;
    try {
      await TextOverlay.image(texts, w: 0, h: 0,
          extra: (c, s) => LogoStamp.paint(c, s, icon: icon, corner: Offset.zero));
    } catch (e) {
      err = e;
    }
    // ignore: avoid_print
    print('ZERO_SIZE_ERR=${err.runtimeType}');
  });

  test('قص ١٠:١', () async {
    final icon = await _fakeIcon();
    final h = (512 * 1 / 10).round().clamp(1, 2048);
    final img = await TextOverlay.image(texts, w: 512, h: h,
        extra: (c, s) => LogoStamp.paint(c, s, icon: icon, corner: const Offset(0.2, 0.1)));
    expect(img!.height, h);
  });
}

Future<ui.Image> _fakeIcon() async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.drawRect(const Rect.fromLTWH(0, 0, 64, 64), Paint()..color = const Color(0xFFFFD84D));
  return rec.endRecording().toImage(64, 64);
}

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/text_overlay.dart';

/// النص على الستيكر: الهروب من محارف ffmpeg، والحد الأقصى ٣ نصوص، والفلتر.
void main() {
  test('الهروب من محارف ffmpeg الخطرة', () {
    expect(StickerText.escape(r'a\b'), r'a\\b');
    expect(StickerText.escape("it's"), r"it\'s");
    expect(StickerText.escape('a:b'), r'a\:b');
    expect(StickerText.escape('50%'), r'50\%');
    expect(StickerText.escape('x,y'), r'x\,y');
  });

  test('النص العربي بيفضل زي ما هو (مفيش محارف خطرة)', () {
    expect(StickerText.escape('ستيكر'), 'ستيكر');
  });

  test('فلتر drawtext بيحط الحجم والموضع صح', () {
    const t = StickerText(text: 'MEOW', size: 0.2, pos: Offset(0.5, 0.25));
    final f = t.toDrawtext(outSize: 512);
    expect(f, contains('fontsize=102'), reason: '٢٠٪ من ٥١٢');
    expect(f, contains('x=256-text_w/2'));
    expect(f, contains('y=128-text_h/2'));
    expect(f, contains('bordercolor=black'), reason: 'الحد الأسود مفعّل');
  });

  test('إطفاء الحد بيشيل borderw', () {
    const t = StickerText(text: 'x', outline: false);
    expect(t.toDrawtext(outSize: 512), isNot(contains('borderw')));
  });

  test('اللون بيتحوّل لصيغة ffmpeg', () {
    const t = StickerText(text: 'x', color: Color(0xFFFFD84D));
    expect(t.colorHex, '0xffd84d');
  });

  test('الخط بيتمرّر كـfontfile ومتحمّل من أصول التطبيق', () {
    const t = StickerText(text: 'x');
    final f = t.toDrawtext(outSize: 512, fontFile: '/tmp/a.ttf');
    expect(f, startsWith("drawtext=fontfile='/tmp/a.ttf':"));
    // من غير خط (زي الويب) مفيش fontfile
    expect(t.toDrawtext(outSize: 512), startsWith('drawtext=text='));
  });

  test('الحد الأقصى ٣ نصوص', () {
    expect(StickerText.maxCount, 3);
  });
}

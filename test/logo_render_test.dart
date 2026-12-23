import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/fixed_text.dart';
import 'package:laqta/logo_stamp.dart';
import 'package:laqta/text_overlay.dart';
import 'package:laqta/text_png.dart';

/// بند ١٠ — إثبات إن كلمة «لقطة» بتترسم بخط Cairo فعلًا، مش مربعات.
/// الهارنس الافتراضي مش بيحمّل خطوط pubspec، فبنحمّله هنا من نفس ملف الفونت
/// اللي التطبيق بيشحنه. لو الرسم بـCairo طلع نفس رسم عائلة مش موجودة ⇒
/// يعني الخط مش متسجل، والنص هيطلع مربعات في التطبيق كمان.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const cairoFile = 'assets/fonts/Cairo-Bold.ttf';

  Future<void> loadCairo() async {
    final bytes = await rootBundle.load(cairoFile);
    await (FontLoader('Cairo')..addFont(Future.value(bytes))).load();
  }

  /// بيرسم كلمة «لقطة» بعائلة معيّنة على مربع ٢٠٠×٢٠٠ ويرجّع عدد البكسلات المعتمة.
  Future<int> inkFor(String family, {String text = 'لقطة'}) async {
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    final style = TextStyle(
      fontFamily: family,
      fontWeight: FontWeight.w700,
      fontSize: 64,
      color: const Color(0xFFFFFFFF),
    );
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.rtl,
    )..layout();
    painter.paint(canvas, const Offset(20, 60));
    final img = await rec.endRecording().toImage(200, 200);
    final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    final bytes = data!.buffer.asUint8List();
    var ink = 0;
    for (var i = 3; i < bytes.length; i += 4) {
      if (bytes[i] > 0) ink++;
    }
    return ink;
  }

  test('ملف خط Cairo موجود في الأصول ومقروء', () async {
    final bytes = await rootBundle.load(cairoFile);
    expect(bytes.lengthInBytes, greaterThan(10000), reason: 'ملف الفونت مش فاضي');
  });

  test('«لقطة» بخط Cairo مختلفة عن المربعات (يعني الخط بيتستخدم)', () async {
    await loadCairo();
    final cairo = await inkFor('Cairo');
    final missing = await inkFor('NoSuchFontFamily');
    expect(cairo, greaterThan(0), reason: 'فيه حبر على الشاشة');
    expect(missing, greaterThan(0), reason: 'العائلة الغلط بترسم مربعات (حبر برضه)');
    // لو Cairo مش متحمّل، الاتنين هيبقوا نفس الرسم بالظبط.
    expect(cairo, isNot(equals(missing)),
        reason: 'لو متساويين يبقى النص بيطلع مربعات');
  });

  test('صورة كاملة: ستيكر عليه النص الثابت والشعار — للمراجعة البصرية', () async {
    await loadCairo();
    final icon = await LogoStamp.loadIcon();
    expect(icon, isNotNull);
    const size = 512;
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    const s = Size(512, 512);
    canvas.drawRect(
        const Rect.fromLTWH(0, 0, 512, 512), Paint()..color = const Color(0xFF2B7A78));
    TextOverlay.paint(canvas, s, const [
      StickerText(
          text: 'نص ثابت',
          color: Color(0xFFFFD84D),
          size: 0.12,
          pos: Offset(0.82, 0.88)),
    ]);
    LogoStamp.paint(canvas, s,
        icon: icon!, corner: LogoStamp.cornerFor(FixedText.positions[8]));
    final img = await rec.endRecording().toImage(size, size);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/tmp/logo_render.png').writeAsBytesSync(data!.buffer.asUint8List());
    expect(File('/tmp/logo_render.png').existsSync(), isTrue);
  });
}

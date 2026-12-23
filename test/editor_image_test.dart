import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/crop.dart';
import 'package:laqta/ffmpeg_tools.dart';
import 'package:laqta/screens/editor_screen.dart';
import 'package:laqta/theme.dart';

/// صورة ثابتة = ستيكر ثابت: نفس أوامر القص والنصوص، بس من غير فيديو ولا صوت.
Future<void> _icons() async {
  // خط أيقونات Material من الـSDK — من غيره الأيقونات بتطلع مربعات في التست.
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/sandbox/sdk/flutter';
  final c = '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (File(c).existsSync()) {
    final bytes = File(c).readAsBytesSync();
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(bytes.buffer))))
        .load();
  }
}

Future<void> _fonts() async {
  final ar = File('test/fonts/NotoSansArabic-Regular.ttf').readAsBytesSync();
  final la = File('test/fonts/DejaVuSans.ttf').readAsBytesSync();
  await (FontLoader('NotoArabic')..addFont(Future.value(ByteData.view(ar.buffer)))).load();
  await (FontLoader('DejaVuSans')..addFont(Future.value(ByteData.view(la.buffer)))).load();
  await (FontLoader('Ahem')..addFont(Future.value(ByteData.view(ar.buffer)))).load();
}

ThemeData _theme([Brightness b = Brightness.dark]) {
  final base = buildTheme(b);
  const fam = TextStyle(fontFamily: 'NotoArabic', fontFamilyFallback: ['DejaVuSans']);
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'NotoArabic', fontFamilyFallback: ['DejaVuSans']),
    primaryTextTheme:
        base.primaryTextTheme.apply(fontFamily: 'NotoArabic', fontFamilyFallback: ['DejaVuSans']),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(textStyle: fam.copyWith(fontSize: 17, fontWeight: FontWeight.w800))),
    textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(textStyle: fam.copyWith(fontSize: 15, fontWeight: FontWeight.w700))),
  );
}

Future<void> _shot(WidgetTester tester, String name) async {
  final boundary = tester.binding.renderViewElement!.findRenderObject()!;
  RenderRepaintBoundary? rb;
  void visit(RenderObject o) {
    if (rb != null) return;
    if (o is RenderRepaintBoundary) {
      rb = o;
      return;
    }
    o.visitChildren(visit);
  }

  visit(boundary);
  final img = await tester.runAsync(() async {
    final image = await rb!.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes;
  });
  File('/tmp/$name.png').writeAsBytesSync(img!.buffer.asUint8List());
}

void main() {
  test('أمر ستيكر الصورة: قص مربع + تحجيم ٥١٢ + طبقة نص PNG + WebP', () {
    final cmd = FfmpegTools.imageStickerCommand(
      input: '/tmp/a.png',
      crop: const CropBox(x: 10, y: 20, w: 300, h: 300),
      outPath: '/tmp/o.webp',
      overlayPath: '/tmp/t.png',
      q: 80,
    );
    expect(cmd.contains('crop=300:300:10:20'), isTrue);
    expect(cmd.contains('scale=512:512'), isTrue);
    expect(cmd.contains('overlay=0:0'), isTrue); // طبقة النص مش drawtext
    expect(cmd.contains('drawtext'), isFalse);
    expect(cmd.contains('-c:v libwebp'), isTrue);
    expect(cmd.contains('-q:v 80'), isTrue);
    expect(cmd.contains('-an'), isFalse); // مفيش صوت في وضع الصورة
  });

  testWidgets('المحرر بيفتح على صورة ثابتة ويعرض لوحة النص', (tester) async {
    FfmpegTools.disabled = true; // مفيش ffmpeg في التست
    await _fonts();
    await _icons();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    // الصورة بتتحمّل في الزمن الحقيقي — لازم نبني ونرسم جوه runAsync.
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        theme: _theme(),
        home: EditorScreen(imagePath: 'test/fixtures/photo.png'),
      ));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 900));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 50));

    // لوحة النص مقفولة افتراضيًا (زي التصميم)، وشريط المقطع مش موجود في وضع الصورة
    expect(find.textContaining('0/3'), findsWidgets);
    expect(find.byKey(const Key('add-text')), findsNothing);
    expect(find.byKey(const Key('duration-chip')), findsNothing);

    await _shot(tester, 'editor-dark-1');

    // نفتح لوحة النص من زر «نص» وبعدها نضيف نص ونكتبه
    await tester.tap(find.textContaining('0/3').first);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('add-text')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('add-text')));
    await tester.tap(find.byKey(const Key('add-text')));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.ensureVisible(find.byKey(const Key('text-field')));
    await tester.enterText(find.byKey(const Key('text-field')), 'ستيكر');
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('ستيكر'), findsWidgets);

    await tester.tap(find.byKey(const Key('color-3')));
    await tester.pump(const Duration(milliseconds: 50));
    // نرجّع اللوحة لأولها عشان العنوان يبان في الصورة
    await tester.drag(find.byType(SingleChildScrollView).last, const Offset(0, 300));
    await tester.pump(const Duration(milliseconds: 50));
    await _shot(tester, 'editor-dark-2');

    // نفس الشاشة بالثيم الفاتح
    await tester.pumpWidget(MaterialApp(
      theme: _theme(Brightness.light),
      home: EditorScreen(key: const Key('light'), imagePath: 'test/fixtures/photo.png'),
    ));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 900));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.textContaining('0/3').first);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.ensureVisible(find.byKey(const Key('add-text')));
    await tester.tap(find.byKey(const Key('add-text')));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.enterText(find.byKey(const Key('text-field')), 'ستيكر');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.drag(find.byType(SingleChildScrollView).last, const Offset(0, 300));
    await tester.pump(const Duration(milliseconds: 50));
    await _shot(tester, 'editor-light');

    await tester.binding.setSurfaceSize(null);
  });
}

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/ffmpeg_tools.dart';
import 'package:laqta/screens/editor_screen.dart';
import 'package:laqta/theme.dart';

/// شاشة المحرر في وضع الفيديو (شريط المقاطع ظاهر) — فاتح وغامق.
/// مشغّل الفيديو مش متاح في التست، فبنحط صورة ثابتة مكانه ونفس الشاشة الحقيقية.
Future<void> _fonts() async {
  final ar = File('test/fonts/NotoSansArabic-Regular.ttf').readAsBytesSync();
  final la = File('test/fonts/DejaVuSans.ttf').readAsBytesSync();
  await (FontLoader('NotoArabic')..addFont(Future.value(ByteData.view(ar.buffer)))).load();
  await (FontLoader('DejaVuSans')..addFont(Future.value(ByteData.view(la.buffer)))).load();
  await (FontLoader('Ahem')..addFont(Future.value(ByteData.view(ar.buffer)))).load();
}

Future<void> _icons() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/sandbox/sdk/flutter';
  final c = '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (File(c).existsSync()) {
    final bytes = File(c).readAsBytesSync();
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
  }
}

ThemeData _theme(Brightness b) {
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

final _thumbs = [for (var i = 1; i <= 8; i++) 'test/fixtures/th_0$i.jpg'];

void main() {
  for (final e in const [
    (Brightness.dark, 'editor-video-ar-dark'),
    (Brightness.light, 'editor-video-ar-light'),
  ]) {
    testWidgets('صورة المحرر ${e.$2}', (tester) async {
      FfmpegTools.disabled = true;
      await _fonts();
      await _icons();
      final key = GlobalKey();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.runAsync(() async {
        await tester.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _theme(e.$1),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: RepaintBoundary(
              key: key,
              child: EditorScreen(
                videoPath: 'test/fixtures/frame.png',
                testVideoStill: 'test/fixtures/frame.png',
                testThumbs: _thumbs,
              ),
            ),
          ),
        ));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 700));
        await tester.pump();
      });
      await tester.pump(const Duration(milliseconds: 60));

      expect(find.byKey(const Key('duration-chip')), findsOneWidget);
      expect(find.textContaining('9.0'), findsWidgets);
      // لوحة النص مقفولة في وضع الفيديو
      expect(find.byKey(const Key('add-text')), findsNothing);

      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        File('/tmp/${e.$2}.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
      await tester.binding.setSurfaceSize(null);
    });
  }
}

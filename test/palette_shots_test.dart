import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/screens/home_screen.dart';
import 'package:laqta/screens/pick_screen.dart';
import 'package:laqta/theme.dart';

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

ThemeData _theme() {
  final base = T.theme();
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
  final root = tester.binding.renderViewElement!.findRenderObject()!;
  RenderRepaintBoundary? rb;
  void visit(RenderObject o) {
    if (rb != null) return;
    if (o is RenderRepaintBoundary) {
      rb = o;
      return;
    }
    o.visitChildren(visit);
  }

  visit(root);
  final bytes = await tester.runAsync(() async {
    final img = await rb!.toImage(pixelRatio: 2);
    return img.toByteData(format: ui.ImageByteFormat.png);
  });
  File('/tmp/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  testWidgets('صور الشاشات القديمة بعد الباليتة', (tester) async {
    await _fonts();
    await _icons();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(MaterialApp(theme: _theme(), home: const HomeScreen()));
    await tester.pump(const Duration(milliseconds: 200));
    await _shot(tester, 'palette-home');

    await tester.pumpWidget(MaterialApp(theme: _theme(), home: const PickScreen()));
    await tester.pump(const Duration(milliseconds: 200));
    await _shot(tester, 'palette-pick');
    await tester.binding.setSurfaceSize(null);
  });
}

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/app_settings.dart';
import 'package:laqta/screens/pick_screen.dart';
import 'package:laqta/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// صور شاشة الإنشاء بالتصميم المعتمد: فاتح/غامق × عربي/إنجليزي.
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

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.i.load();
    await _fonts();
    await _icons();
  });

  for (final e in const [
    (ThemeMode.light, 'ar', 'create-ar-light', 390.0),
    (ThemeMode.dark, 'ar', 'create-ar-dark', 390.0),
    (ThemeMode.light, 'en', 'create-en-light', 390.0),
    (ThemeMode.dark, 'en', 'create-en-dark', 390.0),
    (ThemeMode.light, 'ar', 'create-ar-light-360', 360.0),
    (ThemeMode.dark, 'ar', 'create-ar-dark-360', 360.0),
  ]) {
    testWidgets('صورة الإنشاء ${e.$3}', (tester) async {
      AppSettings.i.setMode(e.$1);
      AppSettings.i.setLang(e.$2);
      final key = GlobalKey();
      await tester.binding.setSurfaceSize(Size(e.$4, 844));
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        themeMode: AppSettings.i.mode,
        home: Directionality(
          textDirection: e.$2 == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          child: RepaintBoundary(key: key, child: const PickScreen()),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text(e.$2 == 'ar' ? 'إنشاء' : 'Create'), findsOneWidget);
      expect(find.text(e.$2 == 'ar' ? 'اختيار من المعرض' : 'Choose from gallery'), findsOneWidget);
      expect(find.text(e.$2 == 'ar' ? 'لينك' : 'Link'), findsOneWidget);

      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        File('/tmp/${e.$3}.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
      await tester.binding.setSurfaceSize(null);
    });
  }
}

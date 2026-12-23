import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/app_settings.dart';
import 'package:laqta/screens/settings_screen.dart';
import 'package:laqta/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// بيطلّع صور حقيقية من شاشة الإعدادات (الـwidget نفسه) في ٤ حالات:
/// فاتح/غامق × عربي/إنجليزي — للمراجعة البصرية.
Future<void> _loadFont() async {
  final ar = File('test/fonts/NotoSansArabic-Regular.ttf').readAsBytesSync();
  final la = File('test/fonts/DejaVuSans.ttf').readAsBytesSync();
  // العربي في عائلة، واللاتيني في عائلة تانية كـfallback.
  await (FontLoader('NotoArabic')..addFont(Future.value(ByteData.view(ar.buffer)))).load();
  await (FontLoader('DejaVuSans')..addFont(Future.value(ByteData.view(la.buffer)))).load();
  await (FontLoader('Ahem')..addFont(Future.value(ByteData.view(ar.buffer)))).load();
}

ThemeData _withArabicFont(Brightness b) {
  final base = buildTheme(b);
  const fam = TextStyle(fontFamily: 'NotoArabic', fontFamilyFallback: ['DejaVuSans']);
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'NotoArabic', fontFamilyFallback: ['DejaVuSans']),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'NotoArabic', fontFamilyFallback: ['DejaVuSans']),
    appBarTheme: base.appBarTheme.copyWith(
      titleTextStyle: fam.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        color: b == Brightness.dark ? Pal.darkPal.text : Pal.light.text,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(textStyle: fam.copyWith(fontSize: 16.5, fontWeight: FontWeight.w800)),
    ),
  );
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.i.load();
    await _loadFont();
  });

  for (final entry in const [
    (ThemeMode.light, 'ar', 'settings-ar-light'),
    (ThemeMode.light, 'en', 'settings-en-light'),
    (ThemeMode.dark, 'ar', 'settings-ar-dark'),
    (ThemeMode.dark, 'en', 'settings-en-dark'),
  ]) {
    testWidgets('صورة الإعدادات ${entry.$3}', (tester) async {
      AppSettings.i.setMode(entry.$1);
      AppSettings.i.setLang(entry.$2);

      final key = GlobalKey();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _withArabicFont(Brightness.light),
        darkTheme: _withArabicFont(Brightness.dark),
        themeMode: AppSettings.i.mode,
        home: RepaintBoundary(key: key, child: const SettingsScreen()),
      ));
      await tester.pumpAndSettle();

      // نتأكد إن الشاشة فيها نصوصها فعلًا قبل التصوير
      expect(find.text(entry.$2 == 'ar' ? 'الإعدادات' : 'Settings'), findsOneWidget);

      await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('/tmp/${entry.$3}.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
      expect(File('/tmp/${entry.$3}.png').existsSync(), isTrue);
    });
  }
}

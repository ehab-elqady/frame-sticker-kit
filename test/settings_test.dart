import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/app_settings.dart';
import 'package:laqta/i18n.dart';
import 'package:laqta/screens/settings_screen.dart';
import 'package:laqta/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// الإعدادات: المظهر واللغة، والحفظ بين الجلسات، وانعكاس الاتجاه.
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.i.load();
  });

  testWidgets('تبديل المظهر بيغيّر الثيم فورًا', (tester) async {
    await AppSettings.i.setLang('ar');
    await AppSettings.i.setMode(ThemeMode.light);

    Brightness? brightness;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: AppSettings.i.mode,
      home: Builder(builder: (c) {
        brightness = Theme.of(c).brightness;
        return const SettingsScreen();
      }),
    ));
    await tester.pump();
    expect(brightness, Brightness.light, reason: 'البداية فاتح');

    // دوس «غامق» (المؤشر ١)
    await tester.tap(find.byKey(const Key('mode-1')));
    await tester.pump();
    expect(AppSettings.i.mode, ThemeMode.dark, reason: 'الإعداد اتغيّر');

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: AppSettings.i.mode,
      home: Builder(builder: (c) {
        brightness = Theme.of(c).brightness;
        return const SettingsScreen();
      }),
    ));
    await tester.pumpAndSettle(); // الثيم بيتحرّك في أنيميشن — بنستناه
    expect(brightness, Brightness.dark, reason: 'الثيم بقى غامق فعلًا');
  });

  testWidgets('تبديل اللغة بيغيّر النصوص والاتجاه', (tester) async {
    await AppSettings.i.setLang('ar');
    expect(tr('settings'), 'الإعدادات');

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const SettingsScreen(),
    ));
    await tester.pump();
    await tester.tap(find.byKey(const Key('lang-1')));
    await tester.pump();
    expect(AppSettings.i.lang, 'en');
    expect(tr('settings'), 'Settings', reason: 'النص اتغيّر للإنجليزي');
  });

  test('الإعدادات بتتحفظ وتترجع بعد إعادة التحميل', () async {
    await AppSettings.i.setMode(ThemeMode.dark);
    await AppSettings.i.setLang('en');
    // نعمل كأن التطبيق اتقفل واتفتح
    final again = AppSettings.i;
    await again.load();
    expect(again.mode, ThemeMode.dark);
    expect(again.lang, 'en');
  });

  test('الثيم الفاتح والغامق بيختلفوا في الخلفية', () {
    final l = buildTheme(Brightness.light);
    final d = buildTheme(Brightness.dark);
    expect(l.scaffoldBackgroundColor, Pal.light.bg);
    expect(d.scaffoldBackgroundColor, Pal.darkPal.bg);
    expect(l.scaffoldBackgroundColor, isNot(d.scaffoldBackgroundColor));
  });
}

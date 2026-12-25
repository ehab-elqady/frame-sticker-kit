import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/app_info.dart';
import 'package:laqta/license.dart';
import 'package:laqta/models.dart';
import 'dart:io';

import 'package:laqta/ffmpeg_tools.dart';
import 'package:laqta/screens/info_screen.dart';
import 'package:laqta/screens/save_sheet.dart';
import 'package:laqta/store.dart';
import 'package:laqta/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppInfo.i.resetForTests();
  });

  test('الوصف والحقوق بيتحفظوا وبيترجعوا بعد إعادة التشغيل', () async {
    await AppInfo.i.setDescription('ستيكر من فيديو');
    await AppInfo.i.setRights('الفيديو مش ملكي');
    AppInfo.i.resetForTests();
    expect(AppInfo.i.description, isEmpty);
    await AppInfo.i.load();
    expect(AppInfo.i.description, 'ستيكر من فيديو');
    expect(AppInfo.i.rights, 'الفيديو مش ملكي');
  });

  test('سطر حقوق التطبيق بيتزوّد بس لما الشعار يكون شغال', () async {
    // النسخة المدفوعة عشان السويتش هو اللي يتحكم (بند ١٠ من ٢٣/١٢:
    // في المجانية الشعار إجباري).
    await License.i.setPaid(true);
    await AppInfo.i.setRights('الفيديو مش ملكي');
    await AppInfo.i.setLogoOn(false);
    expect(AppInfo.i.logoOn, isFalse);
    expect(AppInfo.i.rightsWithApp, 'الفيديو مش ملكي');

    await AppInfo.i.setLogoOn(true);
    expect(AppInfo.i.rightsWithApp, contains('الفيديو مش ملكي'));
    expect(AppInfo.i.rightsWithApp, contains(AppInfo.appRightsLine));

    // ومفيش حقوق مكتوبة: السطر لوحده.
    await AppInfo.i.setRights('');
    expect(AppInfo.i.rightsWithApp, AppInfo.appRightsLine);
  });

  test('الستيكر بيحفظ الوصف والحقوق ويرجّعهم من الملف', () {
    final s = Sticker(
      id: 'a1',
      webp: 'a1.webp',
      description: 'ستيكر من فيديو',
      rights: 'الفيديو مش ملكي',
    );
    final back = Sticker.fromJson(s.toJson());
    expect(back.description, 'ستيكر من فيديو');
    expect(back.rights, 'الفيديو مش ملكي');
  });

  test('ملف قديم مفيهوش الحقول: بيتقرا فاضي ومش بيرمي الستيكر', () {
    final old = Sticker.fromJson({
      'id': 'old1',
      'webp': 'old1.webp',
      'opus': null,
      'emojis': ['😀'],
      'durationMs': 1200,
      'pinned': true,
    });
    expect(old.id, 'old1');
    expect(old.pinned, isTrue, reason: 'البيانات القديمة بتفضل زي ما هي');
    expect(old.description, isEmpty);
    expect(old.rights, isEmpty);
    // ولو اتحفظ تاني بيكتب الحقول الجديدة من غير ما يخسر القديم.
    final again = Sticker.fromJson(old.toJson());
    expect(again.pinned, isTrue);
    expect(again.durationMs, 1200);
  });

  testWidgets('شاشة الوصف والحقوق: الكتابة بتتحفظ فورًا', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const InfoScreen(),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('info-description')), 'ستيكر من فيديو');
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('info-rights')), 'الفيديو مش ملكي');
    await tester.pumpAndSettle();

    expect(AppInfo.i.description, 'ستيكر من فيديو');
    expect(AppInfo.i.rights, 'الفيديو مش ملكي');
    // مفيش زرار حفظ — كل حرف بيتحفظ.
    expect(find.text('حفظ'), findsNothing);
  });

  testWidgets('الستيكر الجديد بياخد الوصف والحقوق وقت الحفظ', (tester) async {
    FfmpegTools.disabled = true;
    final tmp = Directory.systemTemp.createTempSync('laqta_info');
    Store.i.rootOverride = tmp.path;
    Store.i.packs.clear();
    await Store.i.init();

    await AppInfo.i.setDescription('ستيكر من فيديو');
    await AppInfo.i.setRights('الفيديو مش ملكي');
    await AppInfo.i.setLogoOn(true);

    final webp = File('${tmp.path}/a.webp')..writeAsBytesSync(List.filled(64, 1));
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: SaveSheet(
            webpPath: webp.path,
            opusPath: null,
            durationMs: 1000,
            onSaved: (_) {},
            onCancel: () {},
          ),
        ),
      ));
      await tester.pump();
      await tester.tap(find.text('حفظ'));
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await tester.pump();
    });

    final s = Store.i.packs.first.stickers.first;
    expect(s.description, 'ستيكر من فيديو');
    // الشعار شغال ⇒ سطر حقوق التطبيق اتزوّد.
    expect(s.rights, contains('الفيديو مش ملكي'));
    expect(s.rights, contains(AppInfo.appRightsLine));
    Store.i.rootOverride = null;
  });
}

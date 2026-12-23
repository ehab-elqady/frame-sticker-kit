import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/ffmpeg_tools.dart';
import 'package:laqta/screens/save_sheet.dart';
import 'package:laqta/store.dart';
import 'package:laqta/theme.dart';

/// المسار اللي كان بيطلع شاشة سودا: حفظ أول ستيكر في حزمة جديدة، وبعدين ستيكر تاني في نفس الحزمة.
void main() {
  testWidgets('حفظ: حزمة جديدة ثم نفس الحزمة — مفيش استثناء وباقي Scaffold', (tester) async {
    FfmpegTools.disabled = true;
    final tmp = Directory.systemTemp.createTempSync('laqta_test');
    Store.i.rootOverride = tmp.path;
    Store.i.packs.clear();
    await Store.i.init();

    final webp1 = File('${tmp.path}/a.webp')..writeAsBytesSync(List.filled(64, 1));
    final webp2 = File('${tmp.path}/b.webp')..writeAsBytesSync(List.filled(64, 2));

    await tester.runAsync(() async {
      // ١) حزمة جديدة
      await tester.pumpWidget(MaterialApp(
        theme: T.theme(),
        home: Scaffold(
          body: SaveSheet(
            webpPath: webp1.path,
            opusPath: null,
            durationMs: 2000,
            onSaved: (_) {},
            onCancel: () {},
          ),
        ),
      ));
      await tester.pump();
      await tester.enterText(find.byType(TextField).first, 'حزمة الاختبار');
      await tester.pump();
      await tester.tap(find.text('حفظ'));
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await tester.pump();

      expect(Store.i.packs.length, 1, reason: 'الحزمة الجديدة اتعملت');
      expect(Store.i.packs.first.stickers.length, 1, reason: 'الستيكر الأول اتحفظ');
      expect(Store.i.packs.first.stickers.first.opus, isNull, reason: 'بدون صوت = مسار صوت فاضي');

      // ٢) نفس الحزمة
      await tester.pumpWidget(MaterialApp(
        theme: T.theme(),
        home: Scaffold(
          body: SaveSheet(
            webpPath: webp2.path,
            opusPath: null,
            durationMs: 1500,
            onSaved: (_) {},
            onCancel: () {},
          ),
        ),
      ));
      await tester.pump();
      await tester.tap(find.widgetWithText(InkWell, 'حزمة الاختبار').first);
      await tester.pump();
      await tester.tap(find.text('حفظ'));
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await tester.pump();

      expect(Store.i.packs.length, 1, reason: 'مفيش حزمة زيادة');
      expect(Store.i.packs.first.stickers.length, 2, reason: 'الستيكر التاني اتحفظ في نفس الحزمة');
      expect(Store.i.packs.first.imageDataVersion, greaterThan(1), reason: 'الإصدار اتزوّد');
    });

    expect(tester.takeException(), isNull);
    expect(find.byType(Scaffold), findsWidgets);
  }, timeout: const Timeout(Duration(seconds: 60)));
}

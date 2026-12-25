import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/ffmpeg_tools.dart';
import 'package:laqta/screens/save_sheet.dart';
import 'package:laqta/store.dart';
import 'package:laqta/theme.dart';

/// بند ٦: بعد ما تحفظ، لو رجعت عدّلت وحفظت تاني في نفس الحزمة —
/// لازم يسأل: «نسخة جديدة» ولا «أكتب على القديم»؟ والكتابة على القديم
/// بتحل مكان الستيكر (مش بتضيف واحد جديد) وبتستبدل الملف على القرص فعلاً.
void main() {
  testWidgets('سؤال الكتابة على القديم + الاستبدال الحقيقي', (tester) async {
    FfmpegTools.disabled = true;
    final tmp = Directory.systemTemp.createTempSync('laqta_ow');
    Store.i.rootOverride = tmp.path;
    Store.i.packs.clear();
    await Store.i.init();

    final first = File('${tmp.path}/a.webp')..writeAsBytesSync(List.filled(64, 7));
    final second = File('${tmp.path}/b.webp')..writeAsBytesSync(List.filled(64, 9));

    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        theme: T.theme(),
        home: Scaffold(
          body: SaveSheet(
            webpPath: first.path,
            opusPath: null,
            durationMs: 2000,
            onSaved: (_) {},
            onCancel: () {},
          ),
        ),
      ));
      await tester.pump();
      await tester.enterText(find.byType(TextField).first, 'حزمة');
      await tester.pump();
      await tester.tap(find.text('حفظ'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await tester.pump();
      expect(Store.i.packs.first.stickers.length, 1);

      final pack = Store.i.packs.first;
      final sid = pack.stickers.first.id;
      final onDisk = File('${Store.i.packDir(pack).path}/$sid.webp');

      // نفس الحزمة، بس المرة دي المحرر عارف إن فيه ستيكر محفوظ من نفس المقطع.
      await tester.pumpWidget(MaterialApp(
        theme: T.theme(),
        home: Scaffold(
          body: SaveSheet(
            webpPath: second.path,
            opusPath: null,
            durationMs: 3000,
            sameSourcePack: pack,
            sameSourceStickerId: sid,
            onSaved: (_) {},
            onCancel: () {},
          ),
        ),
      ));
      await tester.pump();
      expect(find.byKey(const Key('overwrite-choice')), findsNothing,
          reason: 'السؤال مبيظهرش قبل ما تختار الحزمة');

      await tester.tap(find.widgetWithText(InkWell, 'حزمة').first);
      await tester.pump();
      expect(find.byKey(const Key('overwrite-choice')), findsOneWidget);
      expect(find.text('نسخة جديدة'), findsOneWidget);

      await tester.tap(find.byKey(const Key('pick-overwrite')));
      await tester.pump();
      await tester.tap(find.text('حفظ'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await tester.pump();

      expect(Store.i.packs.first.stickers.length, 1,
          reason: 'الكتابة على القديم مش بتضيف ستيكر جديد');
      expect(onDisk.readAsBytesSync().first, 9,
          reason: 'الملف على القرص اتستبدل فعلاً');
      expect(Store.i.packs.first.stickers.first.durationMs, 3000,
          reason: 'مدة الستيكر اتحدّثت');
    });
  });

  testWidgets('«نسخة جديدة» بتضيف ستيكر تاني', (tester) async {
    FfmpegTools.disabled = true;
    final tmp = Directory.systemTemp.createTempSync('laqta_ow2');
    Store.i.rootOverride = tmp.path;
    Store.i.packs.clear();
    await Store.i.init();

    final a = File('${tmp.path}/a.webp')..writeAsBytesSync(List.filled(32, 1));
    final b = File('${tmp.path}/b.webp')..writeAsBytesSync(List.filled(32, 2));

    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        theme: T.theme(),
        home: Scaffold(
          body: SaveSheet(
              webpPath: a.path,
              opusPath: null,
              durationMs: 1000,
              onSaved: (_) {},
              onCancel: () {}),
        ),
      ));
      await tester.pump();
      await tester.enterText(find.byType(TextField).first, 'ح');
      await tester.pump();
      await tester.tap(find.text('حفظ'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await tester.pump();

      final pack = Store.i.packs.first;
      final sid = pack.stickers.first.id;

      await tester.pumpWidget(MaterialApp(
        theme: T.theme(),
        home: Scaffold(
          body: SaveSheet(
            webpPath: b.path,
            opusPath: null,
            durationMs: 1000,
            sameSourcePack: pack,
            sameSourceStickerId: sid,
            onSaved: (_) {},
            onCancel: () {},
          ),
        ),
      ));
      await tester.pump();
      await tester.tap(find.widgetWithText(InkWell, 'ح').first);
      await tester.pump();
      await tester.tap(find.byKey(const Key('pick-new-copy')));
      await tester.pump();
      await tester.tap(find.text('حفظ'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await tester.pump();

      expect(Store.i.packs.first.stickers.length, 2,
          reason: 'نسخة جديدة = ستيكر تاني');
    });
  });
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/models.dart';
import 'package:laqta/screens/pack_screen.dart';
import 'package:laqta/store.dart';
import 'package:laqta/theme.dart';
import 'package:laqta/widgets/sticker_preview.dart';
import 'package:laqta/widgets/sticker_result.dart';

/// بند ١٢ (المعاينة والصوت): الضغطة على الستيكر بتفتح معاينة كبيرة،
/// وعلامة 🔊 بتظهر على كل ستيكر عنده صوت وبتغيب عن اللي من غير صوت.
void main() {
  late Directory tmp;
  late String packId;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('laqta_preview');
    Store.i.rootOverride = tmp.path;
    Store.i.packs.clear();
    await Store.i.init();
    final p = await Store.i.createPack('حزمة');
    final png = File('test/fixtures/photo.png').readAsBytesSync();
    for (final s in [
      Sticker(id: 'snd', webp: 'snd.webp', description: 'بصوت'),
      Sticker(id: 'mute', webp: 'mute.webp', description: 'صامت'),
    ]) {
      p.stickers.add(s);
      File('${Store.i.packDir(p).path}/${s.id}.webp').writeAsBytesSync(png);
    }
    // صوت حقيقي على ستيكر واحد بس
    final opus = File('${tmp.path}/in.opus')..writeAsBytesSync(List.filled(32, 7));
    await Store.i.setStickerSound(p, p.stickers.first, opus.path);
    await Store.i.save();
    packId = p.id;
  });

  testWidgets('علامة 🔊 على اللي عنده صوت بس', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: T.theme(),
      home: PackScreen(packId: packId),
    ));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const Key('sound-badge')), findsOneWidget,
        reason: 'ستيكر واحد عنده صوت = علامة واحدة');
  });

  testWidgets('الضغطة على الستيكر بتفتح المعاينة الكبيرة', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: T.theme(),
      home: PackScreen(packId: packId),
    ));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const Key('sticker-preview')), findsNothing);
    await tester.tap(find.byKey(const Key('sticker-card-snd')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('sticker-preview')), findsOneWidget);
    expect(find.byKey(const Key('preview-play')), findsOneWidget,
        reason: 'الستيكر اللي عنده صوت لازم يبان له زرار تشغيل');

    await tester.tap(find.byKey(const Key('preview-close')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('sticker-preview')), findsNothing);
  });

  testWidgets('المعاينة من غير صوت: مفيش زرار تشغيل', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: T.theme(),
      home: PackScreen(packId: packId),
    ));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byKey(const Key('sticker-card-mute')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('sticker-preview')), findsOneWidget);
    expect(find.byKey(const Key('preview-play')), findsNothing);
    expect(find.byKey(const Key('preview-mute')), findsOneWidget);
  });

  testWidgets('ملف الصوت المفقود = من غير صوت (مش crash)', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: T.theme(),
      home: StickerPreview(
        webpPath: '${tmp.path}/x.webp',
        opusPath: '${tmp.path}/missing.opus',
      ),
    ));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('preview-play')), findsNothing);
    expect(find.byKey(const Key('preview-mute')), findsOneWidget);
  });

  testWidgets('شاشة النتيجة: علامة الصوت موجودة لو فيه صوت', (tester) async {
    final webp = '${Store.i.packDir(Store.i.packs.single).path}/snd.webp';
    final opus = Store.i.soundFile(Store.i.packs.single, Store.i.packs.single.stickers.first)!.path;

    await tester.pumpWidget(MaterialApp(
      theme: T.theme(),
      home: Scaffold(
        body: StickerResultView(
          webpPath: webp,
          framePath: webp,
          opusPath: opus,
          durationMs: 1200,
          note: '',
          onAddToWhatsApp: () {},
          onNewPack: () {},
          onBackToEdit: () {},
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('result-sound-badge')), findsOneWidget);

    await tester.pumpWidget(MaterialApp(
      theme: T.theme(),
      home: Scaffold(
        body: StickerResultView(
          webpPath: webp,
          framePath: webp,
          opusPath: null,
          durationMs: 1200,
          note: '',
          onAddToWhatsApp: () {},
          onNewPack: () {},
          onBackToEdit: () {},
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('result-sound-badge')), findsNothing);
  });
}

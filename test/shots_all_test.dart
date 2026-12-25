import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/app_settings.dart';
import 'package:laqta/download_log.dart';
import 'package:laqta/ffmpeg_tools.dart';
import 'package:laqta/models.dart';
import 'package:laqta/screens/download_log_screen.dart';
import 'package:laqta/screens/editor_screen.dart';
import 'package:laqta/screens/pack_screen.dart';
import 'package:laqta/screens/save_sheet.dart';
import 'package:laqta/widgets/sticker_result.dart';
import 'package:laqta/store.dart';
import 'package:laqta/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    // مسار محمول: مجلد مؤقت افتراضيًا (شغال على أي رانر)، وبيتغيّر
    // بمتغير البيئة LAQTA_SHOTS_DIR لو عايز تحتفظ بالصور.
    final dir = Directory(Platform.environment['LAQTA_SHOTS_DIR'] ??
        '${Directory.systemTemp.path}/laqta-shots');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  // بنمسح مجلد الصور قبل التشغيل عشان ميتضخّمش مع كل ران.
  setUpAll(() {
    final dir = Directory(Platform.environment['LAQTA_SHOTS_DIR'] ??
        '${Directory.systemTemp.path}/laqta-shots');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.i.load();
    AppSettings.i.setMode(ThemeMode.dark);
    AppSettings.i.setLang('ar');
    await _fonts();
    await _icons();
  });

  testWidgets('شيت متقدم', (tester) async {
    FfmpegTools.disabled = true;
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.runAsync(() async {
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _theme(Brightness.dark),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: const EditorScreen(imagePath: 'test/fixtures/photo.png'),
          ),
        ),
      ));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 600));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.textContaining('تكبير').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('متقدم'), findsWidgets, reason: 'الشيت لازم يفتح');
    await _shot(tester, key, '01-advanced-sheet');
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('الحفظ + سؤال الكتابة على القديم', (tester) async {
    FfmpegTools.disabled = true;
    final key = GlobalKey();
    late String sid;
    late Pack pack;
    await tester.runAsync(() async {
      final tmp = Directory.systemTemp.createTempSync('shots_save');
      Store.i.rootOverride = tmp.path;
      Store.i.packs.clear();
      await Store.i.init();
      pack = await Store.i.createPack('حزمة الشغل');
      final png = File('test/fixtures/photo.png').readAsBytesSync();
      for (var i = 0; i < 3; i++) {
        final s = Sticker(id: 's$i', webp: 's$i.webp', description: 'قطة $i');
        pack.stickers.add(s);
        File('${Store.i.packDir(pack).path}/${s.id}.webp').writeAsBytesSync(png);
      }
      await Store.i.save();
      sid = pack.stickers.first.id;
    });
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.dark),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
            body: SaveSheet(
              webpPath: 'test/fixtures/photo.png',
              opusPath: null,
              durationMs: 2000,
              sameSourcePack: pack,
              sameSourceStickerId: sid,
              onSaved: (_) {},
              onCancel: () {},
            ),
        ),
      ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.widgetWithText(InkWell, 'حزمة الشغل').first);
    await tester.pump(const Duration(milliseconds: 100));
    await _shot(tester, key, '03-save-overwrite');
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('شاشة الحزمة: فلتر + تحديد', (tester) async {
    FfmpegTools.disabled = true;
    final key = GlobalKey();
    late Pack pack;
    await tester.runAsync(() async {
      final tmp = Directory.systemTemp.createTempSync('shots_pack');
      Store.i.rootOverride = tmp.path;
      Store.i.packs.clear();
      await Store.i.init();
      pack = await Store.i.createPack('حزمة القطط');
      final png = File('test/fixtures/photo.png').readAsBytesSync();
      for (var i = 0; i < 3; i++) {
        final d = ['قطة بتضحك', 'كلب', 'قطة نايمة'][i];
        final s = Sticker(id: 'p$i', webp: 'p$i.webp', description: d);
        pack.stickers.add(s);
        File('${Store.i.packDir(pack).path}/${s.id}.webp').writeAsBytesSync(png);
      }
      await Store.i.save();
    });
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.dark),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: PackScreen(packId: pack.id),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byKey(const Key('pack-filter')), 'قطة');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.textContaining('تحديد الكل').first);
    await tester.pump(const Duration(milliseconds: 100));
    await _shot(tester, key, '04-pack-filter-select');
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('سجل التحميلات + الكاش', (tester) async {
    final key = GlobalKey();
    await tester.runAsync(() async {
      final tmp = Directory.systemTemp.createTempSync('shots_log');
      Store.i.rootOverride = tmp.path;
      Store.i.packs.clear();
      await Store.i.init();
      DownloadLog.i.resetForTests();
      await DownloadLog.i.init(Store.i.root);
      final a = DownloadLog.i.start('https://www.facebook.com/reel/1111111111');
      DownloadLog.i.finish(a, DownloadStatus.complete);
      final b = DownloadLog.i.start('https://www.tiktok.com/@x/video/2222222222');
      DownloadLog.i.finish(b, DownloadStatus.failed, reason: 'الرابط مالقاش فيديو');
      final c = DownloadLog.i.start('https://www.facebook.com/watch/?v=3333333333');
      DownloadLog.i.finish(c, DownloadStatus.stopped, reason: 'الشاشة اتقفلت قبل ما التنزيل يخلص');
    });
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.dark),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: const DownloadLogScreen(),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await _shot(tester, key, '05-download-log');
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('شاشة النتيجة', (tester) async {
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.dark),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: StickerResultView(
              webpPath: 'test/fixtures/photo.png',
              framePath: 'test/fixtures/photo.png',
              opusPath: null,
              durationMs: 2400,
              note: '',
              onAddToWhatsApp: () {},
              onNewPack: () {},
              onBackToEdit: () {},
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await _shot(tester, key, '08-result-view');
    await tester.binding.setSurfaceSize(null);
  });
}

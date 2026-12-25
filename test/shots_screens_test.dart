import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/app_info.dart';
import 'package:laqta/app_settings.dart';
import 'package:laqta/download_log.dart';
import 'package:laqta/ffmpeg_tools.dart';
import 'package:laqta/fixed_text.dart';
import 'package:laqta/license.dart';
import 'package:laqta/models.dart';
import 'package:laqta/screens/download_log_screen.dart';
import 'package:laqta/screens/editor_screen.dart';
import 'package:laqta/screens/fixed_text_screen.dart';
import 'package:laqta/screens/info_screen.dart';
import 'package:laqta/screens/pack_screen.dart';
import 'package:laqta/screens/pick_screen.dart';
import 'package:laqta/screens/save_sheet.dart';
import 'package:laqta/screens/settings_screen.dart';
import 'package:laqta/screens/sticker_text_screen.dart';
import 'package:laqta/store.dart';
import 'package:laqta/theme.dart';
import 'package:laqta/widgets/sticker_result.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// صور كل الشاشات في الوضعين — خطوط حقيقية (Cairo + Font Awesome + MaterialIcons)
/// وصور حقيقية مفكوكة، عشان مفيش مربعات فاضية.
final _outDir = Directory(Platform.environment['LAQTA_SHOTS_DIR'] ??
    '${Directory.systemTemp.path}/laqta-shots');

Future<void> _loadFont(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  await (FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
}

Future<void> _fonts() async {
  // خطوط البناء الحقيقي نفسه (build/web): Cairo + MaterialIcons + Font Awesome
  // من assets التطبيق، مش من الـSDK — عشان مفيش أيقونة تطلع مربع.
  const web = 'build/web/assets';
  await _loadFont('Cairo', '$web/assets/fonts/Cairo-Bold.ttf');
  await _loadFont('MaterialIcons', '$web/fonts/MaterialIcons-Regular.otf');
  await _loadFont('packages/font_awesome_flutter/FontAwesomeSolid',
      '$web/packages/font_awesome_flutter/lib/fonts/Font-Awesome-7-Free-Solid-900.otf');
  await _loadFont('packages/font_awesome_flutter/FontAwesomeRegular',
      '$web/packages/font_awesome_flutter/lib/fonts/Font-Awesome-7-Free-Regular-400.otf');
  await _loadFont('packages/font_awesome_flutter/FontAwesomeBrands',
      '$web/packages/font_awesome_flutter/lib/fonts/Font-Awesome-7-Brands-Regular-400.otf');
}

ThemeData _theme(Brightness b) {
  final base = buildTheme(b);
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'Cairo'),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Cairo'),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 17, fontWeight: FontWeight.w800))),
    textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
            textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 15, fontWeight: FontWeight.w700))),
  );
}

/// صور حقيقية في اللقطات: `Image.file` بيفك تشفيره في زمن حقيقي، فالـpump
/// لازم يحصل **جوه** `runAsync` (وإلا الـframe بيتعمل في fake-async والكولباك
/// الحقيقي مش بيوصل). precacheImage لوحده بيعمل deadlock هنا.
Future<void> _decodeImages(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }
  });
  await tester.pump(const Duration(milliseconds: 40));
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  // كل لقطة بتفك صورها الأول — وإلا الصور بتطلع مربعات فاضية.
  await _decodeImages(tester);
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    if (!_outDir.existsSync()) _outDir.createSync(recursive: true);
    File('${_outDir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

/// شجرة الاختبار: RepaintBoundary فوق MaterialApp عشان الشيتات والـdialogs تتصور.
Widget _app(GlobalKey key, Brightness b, Widget home) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _theme(b),
        home: Directionality(textDirection: TextDirection.rtl, child: home),
      ),
    );

void main() {
  late Directory tmp;

  setUpAll(() async {
    if (_outDir.existsSync()) _outDir.deleteSync(recursive: true);
    _outDir.createSync(recursive: true);
    await _fonts();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.i.load();
    await License.i.load();
    await AppInfo.i.load();
    await FixedText.i.load();
    FfmpegTools.disabled = true;
    tmp = Directory.systemTemp.createTempSync('laqta_shots');
    Store.i.rootOverride = tmp.path;
    Store.i.packs.clear();
    await Store.i.init();
    DownloadLog.i.resetForTests();
    await DownloadLog.i.init(Store.i.root);
    DownloadLog.i.entries.clear();
  });

  for (final b in [Brightness.light, Brightness.dark]) {
    final mode = b == Brightness.light ? 'light' : 'dark';

    testWidgets('الرئيسية/الإنشاء $mode', (tester) async {
      final key = GlobalKey();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(_app(key, b, PickScreen()));
      await tester.pump(const Duration(milliseconds: 200));
      await _shot(tester, key, '01-create-$mode');
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('المحرر (صورة) $mode', (tester) async {
      final key = GlobalKey();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(_app(key, b, EditorScreen(imagePath: 'test/fixtures/photo.png')));
      await tester.pump(const Duration(milliseconds: 200));
      // فك تشفير حقيقي: بنسيب الـevent loop الحقيقي يشتغل شوية بدل precacheImage
      // اللي بيعمل deadlock جوه fake-async.
      await _decodeImages(tester);
      await _shot(tester, key, '02-editor-image-$mode');
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('المحرر (فيديو) $mode', (tester) async {
      final key = GlobalKey();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(_app(
          key,
          b,
          EditorScreen(
            videoPath: 'test/fixtures/photo.png',
            testVideoStill: 'test/fixtures/photo.png',
            testThumbs: const [
              'test/fixtures/th_01.jpg',
              'test/fixtures/th_02.jpg',
              'test/fixtures/th_03.jpg',
            ],
          )));
      await tester.pump(const Duration(milliseconds: 200));
      // فك تشفير حقيقي: بنسيب الـevent loop الحقيقي يشتغل شوية بدل precacheImage
      // اللي بيعمل deadlock جوه fake-async.
      await _decodeImages(tester);
      await _shot(tester, key, '03-editor-video-$mode');
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('شيت متقدم $mode', (tester) async {
      final key = GlobalKey();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(_app(key, b, EditorScreen(imagePath: 'test/fixtures/photo.png')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.textContaining('تكبير').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await _shot(tester, key, '04-advanced-$mode');
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('الحفظ/الكتابة على القديم $mode', (tester) async {
      final key = GlobalKey();
      late Pack pack;
      await tester.runAsync(() async {
        pack = await Store.i.createPack('حزمة الأصدقاء');
        final png = File('test/fixtures/photo.png').readAsBytesSync();
        for (var i = 0; i < 3; i++) {
          final s = Sticker(id: 's$i', webp: 's$i.webp', description: 'قطة $i');
          pack.stickers.add(s);
          File('${Store.i.packDir(pack).path}/${s.id}.webp').writeAsBytesSync(png);
        }
        await Store.i.save();
      });
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(_app(
          key,
          b,
          Scaffold(
            body: SaveSheet(
              webpPath: 'test/fixtures/photo.png',
              opusPath: null,
              durationMs: 2400,
              sameSourcePack: pack,
              sameSourceStickerId: pack.stickers.first.id,
              onSaved: (_) {},
              onCancel: () {},
            ),
          )));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.widgetWithText(InkWell, 'حزمة الأصدقاء').first);
      await tester.pump(const Duration(milliseconds: 200));
      await _shot(tester, key, '05-save-overwrite-$mode');
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('الحزمة $mode', (tester) async {
      final key = GlobalKey();
      late Pack pack;
      await tester.runAsync(() async {
        pack = await Store.i.createPack('حزمة القطط');
        final png = File('test/fixtures/photo.png').readAsBytesSync();
        for (final d in ['قطة بتضحك', 'كلب', 'قطة نايمة', 'ستيكر رابع']) {
          final s = Sticker(
              id: 'p${pack.stickers.length}',
              webp: 'p${pack.stickers.length}.webp',
              description: d);
          pack.stickers.add(s);
          File('${Store.i.packDir(pack).path}/${s.id}.webp').writeAsBytesSync(png);
        }
        await Store.i.save();
      });
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(_app(key, b, PackScreen(packId: pack.id)));
      await tester.pump(const Duration(milliseconds: 200));
      // فك تشفير حقيقي: بنسيب الـevent loop الحقيقي يشتغل شوية بدل precacheImage
      // اللي بيعمل deadlock جوه fake-async.
      await _decodeImages(tester);
      await _shot(tester, key, '06-pack-$mode');
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('الحزمة: فلتر + تحديد $mode', (tester) async {
      final key = GlobalKey();
      late Pack pack;
      await tester.runAsync(() async {
        pack = await Store.i.createPack('حزمة القطط');
        final png = File('test/fixtures/photo.png').readAsBytesSync();
        for (final d in ['قطة بتضحك', 'كلب', 'قطة نايمة', 'ستيكر رابع']) {
          final s = Sticker(
              id: 'q${pack.stickers.length}',
              webp: 'q${pack.stickers.length}.webp',
              description: d);
          pack.stickers.add(s);
          File('${Store.i.packDir(pack).path}/${s.id}.webp').writeAsBytesSync(png);
        }
        await Store.i.save();
      });
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(_app(key, b, PackScreen(packId: pack.id)));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.enterText(find.byKey(const Key('pack-filter')), 'قطة');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.textContaining('تحديد الكل').first);
      await tester.pump(const Duration(milliseconds: 200));
      await _shot(tester, key, '07-pack-select-$mode');
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('سجل التحميلات $mode', (tester) async {
      final key = GlobalKey();
      final a = DownloadLog.i.start('https://www.facebook.com/reel/1111111111');
      DownloadLog.i.finish(a, DownloadStatus.complete);
      final b2 = DownloadLog.i.start('https://www.tiktok.com/@ahmed/video/2222222222');
      DownloadLog.i.finish(b2, DownloadStatus.failed, reason: 'الرابط مالقاش فيديو');
      final c = DownloadLog.i.start('https://www.facebook.com/watch/?v=3333333333');
      DownloadLog.i.finish(c, DownloadStatus.stopped, reason: 'الشاشة اتقفلت قبل ما التنزيل يخلص');
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(_app(key, b, DownloadLogScreen()));
      await tester.pump(const Duration(milliseconds: 200));
      await _shot(tester, key, '08-log-$mode');
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('الإعدادات $mode', (tester) async {
      final key = GlobalKey();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(_app(key, b, SettingsScreen()));
      await tester.pump(const Duration(milliseconds: 200));
      await _shot(tester, key, '09-settings-$mode');
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('شاشة النتيجة $mode', (tester) async {
      final key = GlobalKey();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(_app(
          key,
          b,
          Scaffold(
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
          )));
      await tester.pump(const Duration(milliseconds: 200));
      // فك تشفير حقيقي: بنسيب الـevent loop الحقيقي يشتغل شوية بدل precacheImage
      // اللي بيعمل deadlock جوه fake-async.
      await _decodeImages(tester);
      await _shot(tester, key, '10-result-$mode');
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('النص الثابت $mode', (tester) async {
      final key = GlobalKey();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(_app(key, b, FixedTextScreen()));
      await tester.pump(const Duration(milliseconds: 200));
      await _shot(tester, key, '11-fixed-text-$mode');
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('نص الملصق $mode', (tester) async {
      final key = GlobalKey();
      late Pack pack;
      late Sticker s;
      await tester.runAsync(() async {
        pack = await Store.i.createPack('حزمة');
        s = Sticker(id: 't1', webp: 't1.webp');
        pack.stickers.add(s);
        File('${Store.i.packDir(pack).path}/t1.webp')
            .writeAsBytesSync(File('test/fixtures/photo.png').readAsBytesSync());
        await Store.i.save();
      });
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(_app(key, b, StickerTextScreen(packId: pack.id, stickerId: s.id)));
      await tester.pump(const Duration(milliseconds: 200));
      await _shot(tester, key, '12-sticker-text-$mode');
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('الوصف والحقوق $mode', (tester) async {
      final key = GlobalKey();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(_app(key, b, InfoScreen()));
      await tester.pump(const Duration(milliseconds: 200));
      await _shot(tester, key, '13-info-$mode');
      await tester.binding.setSurfaceSize(null);
    });
  }
}

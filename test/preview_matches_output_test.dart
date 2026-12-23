import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/crop.dart';
import 'package:laqta/ffmpeg_tools.dart';
import 'package:laqta/text_overlay.dart';
import 'package:laqta/text_png.dart';

/// إثبات إن المعاينة = الناتج:
/// فريم من المعاينة (الويدجت اللي على الشاشة) ضد فريم من الملف الناتج عن ffmpeg،
/// بنفس الـCropRect وبنفس النصوص — والمقارنة بـSSIM/PSNR من ffmpeg نفسه.
const _fixture = 'test/fixtures/photo.png';
const _font = 'assets/fonts/Cairo-Bold.ttf';
const _out = 512;

Future<void> _loadFonts() async {
  final cairo = File(_font).readAsBytesSync();
  await (FontLoader('Cairo')..addFont(Future.value(ByteData.view(cairo.buffer)))).load();
  final ar = File('test/fonts/NotoSansArabic-Regular.ttf').readAsBytesSync();
  await (FontLoader('NotoArabic')..addFont(Future.value(ByteData.view(ar.buffer)))).load();
}

Future<ui.Image> _decodeFixture() async {
  final codec = await ui.instantiateImageCodec(File(_fixture).readAsBytesSync());
  final frame = await codec.getNextFrame();
  return frame.image;
}

Future<String> _sh(String cmd) async {
  final r = await Process.run('bash', ['-lc', cmd]);
  final out = '${r.stdout}\n${r.stderr}';
  if (r.exitCode != 0) fail('فشل الأمر: $cmd\n$out');
  return out;
}

/// بيقارن صورة المعاينة مع صورة الناتج وبيرجّع (ssim, psnr).
Future<({double ssim, double psnr})> _compare(String a, String b) async {
  final out = await _sh(
      'ffmpeg -hide_banner -i "$a" -i "$b" -lavfi "[0:v][1:v]ssim;[0:v][1:v]psnr" -f null - 2>&1');
  double grab(String key) {
    final m = RegExp('$key.*?average:([0-9.]+)', dotAll: true).firstMatch(out);
    return m == null ? double.nan : double.parse(m.group(1)!);
  }

  final ssim = RegExp(r'SSIM.*All:([0-9.]+)').firstMatch(out);
  return (ssim: ssim == null ? double.nan : double.parse(ssim.group(1)!), psnr: grab('PSNR'));
}

Future<ui.Image> _renderPreview(
    WidgetTester tester, CropBox crop, List<StickerText> texts, ui.Image? overlay) async {
  final key = GlobalKey();
  final k = _out / crop.w;
  late final ui.Image photo;
  await tester.runAsync(() async => photo = await _decodeFixture());
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Center(
        child: RepaintBoundary(
          key: key,
          child: SizedBox(
            width: _out.toDouble(),
            height: _out.toDouble(),
            child: ClipRect(
              child: Stack(children: [
                Positioned(
                  left: -crop.x * k,
                  top: -crop.y * k,
                  width: photo.width * k,
                  height: photo.height * k,
                  child: RawImage(image: photo, fit: BoxFit.fill),
                ),
                if (overlay != null)
                  Positioned.fill(child: RawImage(image: overlay, fit: BoxFit.fill)),
              ]),
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 50));
  late final ui.Image img;
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    img = await b.toImage(pixelRatio: 1);
  });
  return img;
}

void main() {
  setUpAll(_loadFonts);

  for (final withText in [false, true]) {
    testWidgets('المعاينة = الناتج (${withText ? 'بنص' : 'من غير نص'})', (tester) async {
      await tester.binding.setSurfaceSize(Size(_out.toDouble(), _out.toDouble()));
      late final ui.Image probe;
      await tester.runAsync(() async => probe = await _decodeFixture());
      final size = (w: probe.width, h: probe.height);
      final shortest = size.w < size.h ? size.w : size.h;
      final side = (shortest * 0.62).round();
      final crop = CropBox(
        x: ((size.w - side) / 2).round(),
        y: ((size.h - side) / 2).round(),
        w: side,
        h: side,
      );
      final texts = withText
          ? const [StickerText(text: 'ehab', size: 0.16, pos: Offset(0.5, 0.45))]
          : const <StickerText>[];

      late final ui.Image? overlay;
      await tester.runAsync(() async => overlay = await TextOverlay.image(texts));
      final img = await _renderPreview(tester, crop, texts, overlay);
      final previewPath = '/tmp/cmp_preview${withText ? '_text' : ''}.png';
      await tester.runAsync(() async {
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        File(previewPath).writeAsBytesSync(data!.buffer.asUint8List());
      });

      // نفس الأمر اللي التطبيق بيصدّر بيه، بنفس الـCropRect والنصوص.
      final webp = '/tmp/cmp_out${withText ? '_text' : ''}.webp';
      final png = '/tmp/cmp_out${withText ? '_text' : ''}.png';
      String? overlayPath;
      await tester.runAsync(() async =>
          overlayPath = await TextOverlay.pngFile(texts, '/tmp/cmp_overlay${withText ? '_text' : ''}.png'));
      final cmd = FfmpegTools.imageStickerCommand(
        input: _fixture,
        crop: crop,
        outPath: webp,
        overlayPath: overlayPath,
        q: 95,
      );
      await tester.runAsync(() async {
        await _sh('ffmpeg $cmd');
        await _sh('ffmpeg -y -hide_banner -loglevel error -i "$webp" "$png"');
      });

      late final ({double ssim, double psnr}) score;
      await tester.runAsync(() async => score = await _compare(previewPath, png));

      // صورة الفرق ×٤ عشان العين تشوفه
      await tester.runAsync(() async {
        await _sh('ffmpeg -y -hide_banner -loglevel error -i "$previewPath" -i "$png" '
            '-lavfi "[0:v][1:v]blend=all_mode=difference,eq=brightness=0.0:contrast=4" '
            '"/tmp/cmp_diff${withText ? '_text' : ''}.png"');
      });

      // ignore: avoid_print
      print('CMP withText=$withText crop=$crop ssim=${score.ssim} psnr=${score.psnr}');

      expect(score.ssim, greaterThan(0.97),
          reason: 'فرق المعاينة عن الناتج أكبر من العتبة');
      await tester.binding.setSurfaceSize(null);
    });
  }
}

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/crop.dart';
import 'package:laqta/ffmpeg_tools.dart';
import 'package:laqta/text_overlay.dart';
import 'package:laqta/text_png.dart';

/// تصدير حقيقي بـffmpeg للمسارين: واتساب ٥١٢×٥١٢ (بحداية بيضا) وPNG حر.
/// مستطيل القص هنا **خارج حدود الصورة** عمدًا عشان نتأكد إن الحشو شفاف.
const _fixture = 'test/fixtures/photo.png';

Future<void> _fonts() async {
  final cairo = File('assets/fonts/Cairo-Bold.ttf').readAsBytesSync();
  await (FontLoader('Cairo')..addFont(Future.value(ByteData.view(cairo.buffer)))).load();
}

Future<String> _sh(String cmd) async {
  final r = await Process.run('bash', ['-lc', cmd]);
  final out = '${r.stdout}\n${r.stderr}';
  if (r.exitCode != 0) fail('فشل: $cmd\n$out');
  return out;
}

Future<({int w, int h})> _dims(String path) async {
  final out = await _sh(
      'ffprobe -v error -select_streams v -show_entries stream=width,height -of csv=p=0 "$path"');
  final parts = out.trim().split(',');
  return (w: int.parse(parts[0]), h: int.parse(parts[1]));
}

void main() {
  setUpAll(_fonts);

  test('تصدير المسارين: واتساب ٥١٢ و PNG حر', () async {
    final texts = const [StickerText(text: 'ehab', size: 0.16, pos: Offset(0.5, 0.45))];

    // مستطيل حر: أوسع من الصورة وأعلى منها → حشو شفاف من ٣ جهات.
    const crop = CropBox(x: -60, y: -40, w: 620, h: 460);

    // مسار واتساب: ٥١٢×٥١٢ + حداية بيضا ٨px
    final waOverlay = await TextOverlay.pngFile(texts, '/tmp/exp_wa_overlay.png');
    final waCmd = FfmpegTools.imageStickerCommand(
      input: _fixture,
      crop: crop,
      outPath: '/tmp/exp_wa.webp',
      overlayPath: waOverlay,
      whiteStroke: true,
      q: 90,
    );
    await _sh('ffmpeg $waCmd');
    await _sh('ffmpeg -y -hide_banner -loglevel error -i /tmp/exp_wa.webp /tmp/exp_wa.png');
    final wa = await _dims('/tmp/exp_wa.png');
    final waKb = (File('/tmp/exp_wa.webp').lengthSync() / 1024).toStringAsFixed(1);

    // مسار PNG الحر: أطول ضلع ١٢٨٠
    final pngSize = FfmpegTools.freePngSize(crop);
    final pngOverlay =
        await TextOverlay.pngFile(texts, '/tmp/exp_png_overlay.png', w: pngSize.w, h: pngSize.h);
    final pngCmd = FfmpegTools.freePngCommand(
      input: _fixture,
      crop: crop,
      outPath: '/tmp/exp_free.png',
      overlayPath: pngOverlay,
    );
    await _sh('ffmpeg $pngCmd');
    final free = await _dims('/tmp/exp_free.png');
    final freeKb = (File('/tmp/exp_free.png').lengthSync() / 1024).toStringAsFixed(1);

    // ignore: avoid_print
    print('EXPORT wa=${wa.w}x${wa.h} ${waKb}KB | free=${free.w}x${free.h} ${freeKb}KB');

    expect(wa.w, 512);
    expect(wa.h, 512);
    expect(File('/tmp/exp_wa.webp').lengthSync(), lessThan(500 * 1024));
    expect(free.w, 1280);
    expect(free.h, (1280 * crop.h / crop.w).round());
    // الحشو شفاف: بيكسل من الركن الشمال العلوي لازم يكون شفاف
    final alpha = await _sh('ffmpeg -hide_banner -loglevel error -i /tmp/exp_free.png '
        '-vf "crop=1:1:2:2,format=rgba" -f rawvideo - | od -An -tu1 | head -1');
    // ignore: avoid_print
    print('CORNER_RGBA=$alpha');
    // شفافية على الأقل في القناة الرابعة
    final bytes = alpha.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).map(int.parse).toList();
    expect(bytes.length, 4);
    expect(bytes[3], 0);
  });
}

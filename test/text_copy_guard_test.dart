import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/ffmpeg_tools.dart';

/// بند ٧ب — الحاجز: نسخة النص ما بتتحفظش إلا لو كل الشروط متحققة.
/// الأصل مش بيتلمس، ومفيش تقليل جودة تلقائي.
void main() {
  test('الأصل كبير أصلاً ⇒ مرفوض قبل أي ترميز', () {
    final r = FfmpegTools.rejectionReason(
      sourceBytes: FfmpegTools.textCopyMaxSourceBytes + 1,
      encodeOk: true,
      resultBytes: 100 * 1024,
      timingSame: true,
    );
    expect(r, isNotNull);
    expect(r, contains('كبير أصلاً'));
  });

  test('الترميز فشل ⇒ مرفوض', () {
    final r = FfmpegTools.rejectionReason(
      sourceBytes: 100 * 1024,
      encodeOk: false,
      resultBytes: null,
      timingSame: true,
    );
    expect(r, contains('مقدرتش'));
  });

  test('الناتج أكبر من ٥٠٠ ك.ب ⇒ مرفوض', () {
    final r = FfmpegTools.rejectionReason(
      sourceBytes: 100 * 1024,
      encodeOk: true,
      resultBytes: 500 * 1024 + 1,
      timingSame: true,
    );
    expect(r, contains('٥٠٠'));
  });

  test('المدة/الفريمات اتغيرت ⇒ مرفوض', () {
    final r = FfmpegTools.rejectionReason(
      sourceBytes: 100 * 1024,
      encodeOk: true,
      resultBytes: 200 * 1024,
      timingSame: false,
    );
    expect(r, contains('مدة'));
  });

  test('كل الشروط متحققة ⇒ مقبول', () {
    expect(
      FfmpegTools.rejectionReason(
        sourceBytes: 100 * 1024,
        encodeOk: true,
        resultBytes: 200 * 1024,
        timingSame: true,
      ),
      isNull,
    );
    // وحد ٥٠٠ ك.ب بالظبط مقبول (واتساب بيقبل لحد ٥٠٠).
    expect(
      FfmpegTools.rejectionReason(
        sourceBytes: 100 * 1024,
        encodeOk: true,
        resultBytes: 500 * 1024,
        timingSame: true,
      ),
      isNull,
    );
  });

  test('أمر الترميز: بياخد الستيكر والطبقة، ومفيش سلّم جودات', () {
    final args = FfmpegTools.addTextArgs('/tmp/a.webp', '/tmp/t.png', '/tmp/o.webp');
    expect(args, contains('/tmp/a.webp'));
    expect(args, contains('/tmp/t.png'));
    expect(args, contains('/tmp/o.webp'));
    expect(args, contains('overlay=0:0'));
    expect(args, contains('-q:v 75'));
    expect(args, contains('-an'), reason: 'الصوت بيتحفظ كملف لوحده');
    // مفيش loop على جودات: أمر واحد بس، ومفيش سقف جودة تلقائي.
    expect(args.split('-c:v').length, 2);
  });
}

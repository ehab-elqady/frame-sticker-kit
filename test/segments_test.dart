import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/segments.dart';

void main() {
  test('من غير استبعاد: مقطع واحد', () {
    final s = keepSegments(startMs: 1000, endMs: 5000);
    expect(s.length, 1);
    expect(s.first.fromMs, 1000);
    expect(s.first.toMs, 5000);
  });

  test('استبعاد في النص: مقطعين', () {
    final s = keepSegments(startMs: 0, endMs: 5000, excluded: [(fromMs: 2000, toMs: 3000)]);
    expect(s.map((e) => '${e.fromMs}-${e.toMs}').toList(), ['0-2000', '3000-5000']);
    expect(keptDurationMs(s), 4000);
  });

  test('استبعاد متداخل', () {
    final s = keepSegments(startMs: 0, endMs: 6000, excluded: [
      (fromMs: 1000, toMs: 2500),
      (fromMs: 2000, toMs: 3000),
    ]);
    expect(s.map((e) => '${e.fromMs}-${e.toMs}').toList(), ['0-1000', '3000-6000']);
  });

  test('استبعاد الكل: فاضي', () {
    expect(keepSegments(startMs: 0, endMs: 3000, excluded: [(fromMs: 0, toMs: 3000)]), isEmpty);
  });

  test('فلتر ffmpeg بالتوقيت المطلق', () {
    final f = keepSegmentsFilter([(fromMs: 0, toMs: 2000), (fromMs: 3000, toMs: 5000)]);
    expect(f, "select='between(t,0.000,2.000)+between(t,3.000,5.000)',setpts=N/FRAME_RATE/TB,");
  });

  test('من غير فترات: فلتر فاضي', () {
    expect(keepSegmentsFilter(const []), '');
  });
}

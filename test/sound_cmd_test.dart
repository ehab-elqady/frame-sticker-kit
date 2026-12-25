import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/ffmpeg_cmd.dart';
import 'package:laqta/segments.dart';

/// بند ٥: مصدر الصوت (فيديو / ملف تاني / بدون) وأمر ffmpeg اللي بيتولد منه.
void main() {
  test('صوت الفيديو من غير استبعاد: -ss/-t زي الأول', () {
    final c = FfmpegCmd.sound(input: 'v.mp4', startMs: 1500, durationMs: 4000, outPath: 'o.opus');
    expect(c, contains('-ss 1.500 -t 4.000 -i "v.mp4"'));
    expect(c, isNot(contains('aselect')));
  });

  test('صوت الفيديو مع استبعاد: aselect بالفترات المطلوبة', () {
    final c = FfmpegCmd.sound(
        input: 'v.mp4',
        startMs: 0,
        durationMs: 6000,
        outPath: 'o.opus',
        exclude: [(fromMs: 2000, toMs: 3000)]);
    expect(c, contains("aselect='between(t,0.000,2.000)+between(t,3.000,6.000)'"));
    expect(c, isNot(contains('-ss ')), reason: 'الاختيار بالفلتر مش بالقَص');
  });

  test('ملف صوت برّه: بيتكرر ويتقص على مدة المقطع', () {
    final c = FfmpegCmd.sound(
        input: 'a.mp3', startMs: 0, durationMs: 5000, outPath: 'o.opus', loop: true);
    expect(c, contains('-stream_loop -1 -i "a.mp3"'));
    expect(c, contains('atrim=0:5.000'));
    expect(c, isNot(contains('aselect')));
  });

  test('فلتر الصوت الفاضي لما مفيش استبعاد', () {
    expect(keepSegmentsAudioFilter(const []), '');
  });
}

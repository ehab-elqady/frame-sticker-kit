// بيطبع أمر ffmpeg للصوت اللي التطبيق بيستخدمه — للتست الحقيقي.
import 'dart:io';
import 'package:laqta/ffmpeg_cmd.dart';
import 'package:laqta/segments.dart';

void main(List<String> a) {
  final input = a[0], start = int.parse(a[1]), dur = int.parse(a[2]), out = a[3];
  final loop = a.length > 4 && a[4] == 'loop';
  final ex = <Range>[];
  for (var i = 5; i + 1 < a.length; i += 2) {
    ex.add((fromMs: int.parse(a[i]), toMs: int.parse(a[i + 1])));
  }
  stdout.write(FfmpegCmd.sound(
      input: input,
      startMs: start,
      durationMs: dur,
      outPath: out,
      exclude: ex,
      loop: loop));
}

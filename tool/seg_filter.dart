// بيطبع فلتر الاختيار اللي التصدير بيستخدمه — للتست الحقيقي على ffmpeg.
import 'dart:io';
import 'package:laqta/segments.dart';

void main(List<String> a) {
  final start = int.parse(a[0]), end = int.parse(a[1]);
  final ex = <Range>[];
  for (var i = 2; i + 1 < a.length; i += 2) {
    ex.add((fromMs: int.parse(a[i]), toMs: int.parse(a[i + 1])));
  }
  final segs = keepSegments(startMs: start, endMs: end, excluded: ex);
  stdout.write(keepSegmentsFilter(segs));
  stderr.writeln('segs=${segs.map((s) => '${s.fromMs}-${s.toMs}').join(',')} kept=${keptDurationMs(segs)}');
}

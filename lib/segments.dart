/// حساب الفترات المطلوبة بعد استبعاد فترات من المقطع.
/// دالة نقيّة — التصدير بيستخدمها، ومفيش نسخة تانية من المعادلة.
typedef Range = ({int fromMs, int toMs});

List<Range> keepSegments({
  required int startMs,
  required int endMs,
  List<Range> excluded = const [],
}) {
  if (endMs <= startMs) return const [];
  final cuts = [...excluded]
      .map((e) => (
            fromMs: e.fromMs.clamp(startMs, endMs),
            toMs: e.toMs.clamp(startMs, endMs),
          ))
      .where((e) => e.toMs > e.fromMs)
      .toList()
    ..sort((a, b) => a.fromMs.compareTo(b.fromMs));

  final out = <Range>[];
  var cursor = startMs;
  for (final c in cuts) {
    if (c.fromMs > cursor) out.add((fromMs: cursor, toMs: c.fromMs));
    if (c.toMs > cursor) cursor = c.toMs;
  }
  if (cursor < endMs) out.add((fromMs: cursor, toMs: endMs));
  return out;
}

/// فلتر ffmpeg لاختيار الفترات دي من المصدر (بتوقيت المصدر).
String keepSegmentsFilter(List<Range> segments) {
  if (segments.isEmpty) return '';
  final parts = segments
      .map((s) =>
          'between(t,${(s.fromMs / 1000).toStringAsFixed(3)},${(s.toMs / 1000).toStringAsFixed(3)})')
      .join('+');
  return "select='$parts',setpts=N/FRAME_RATE/TB,";
}

int keptDurationMs(List<Range> segments) =>
    segments.fold(0, (sum, s) => sum + (s.toMs - s.fromMs));

/// فلتر ffmpeg للصوت: نفس الفترات المطلوبة (بدون setpts للفيديو).
String keepSegmentsAudioFilter(List<Range> segments) {
  if (segments.isEmpty) return '';
  final parts = segments
      .map((s) =>
          'between(t,${(s.fromMs / 1000).toStringAsFixed(3)},${(s.toMs / 1000).toStringAsFixed(3)})')
      .join('+');
  return "aselect='$parts',asetpts=N/SR/TB,";
}

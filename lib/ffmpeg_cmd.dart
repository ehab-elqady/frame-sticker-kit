import 'segments.dart';

/// أوامر ffmpeg كنصوص — من غير أي اعتماد على Flutter، عشان تتست بالحرف.
class FfmpegCmd {
  /// أمر ffmpeg للصوت — دالة نقيّة، عشان التست الحقيقي يشغّل نفس الأمر بالحرف.
  static String sound({
    required String input,
    required int startMs,
    required int durationMs,
    required String outPath,
    List<Range> exclude = const [],
    bool loop = false,
  }) {
    final secs = (durationMs / 1000).toStringAsFixed(3);
    final start = (startMs / 1000).toStringAsFixed(3);
    final segs = keepSegments(
        startMs: startMs, endMs: startMs + durationMs, excluded: exclude);
    final sel = (loop || exclude.isEmpty) ? '' : keepSegmentsAudioFilter(segs);
    final head = loop
        ? '-stream_loop -1 -i "$input" '
        : (sel.isEmpty ? '-ss $start -t $secs -i "$input" ' : '-i "$input" ');
    final trim = loop ? 'atrim=0:$secs,' : '';
    return '-y $head -vn '
        '-ac 1 -ar 48000 -c:a libopus -b:a 32k '
        '-af "$trim${sel}loudnorm,aresample=48000:async=1:first_pts=0" '
        '-map_metadata -1 "$outPath"';
  }

}

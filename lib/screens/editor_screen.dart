import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import '../crop.dart';
import '../ffmpeg_tools.dart';
import '../theme.dart';
import '../widgets/trim_bar.dart';
import 'preview_screen.dart';

/// محرر بسيط: فيديو فوق، شريط زمني بمصغّرات ومقبضين تحت، وزرار واحد للتالي.
class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, required this.videoPath});
  final String videoPath;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  VideoPlayerController? _c;
  MediaInfo? _info;
  bool _ready = false;
  bool _hasAudio = false;
  bool _muted = false;
  bool _busy = false;
  bool _advanced = false;
  String _progress = '';

  List<File> _thumbs = const [];
  Duration _start = Duration.zero;
  Duration _end = Duration.zero;
  Duration _pos = Duration.zero;
  bool _seeking = false;

  double _cropSize = 1.0;
  double _cx = 0.0;
  double _cy = 0.0;

  static const _fps = 15;
  static const _maxMs = 10000;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final info = await FfmpegTools.probe(widget.videoPath);
    final hasAudio = await FfmpegTools.hasAudio(widget.videoPath);
    final c = VideoPlayerController.file(File(widget.videoPath));
    await c.initialize();
    final totalMs = info?.durationMs ?? c.value.duration.inMilliseconds;
    final endMs = totalMs > _maxMs ? _maxMs : totalMs;
    c.addListener(_tick);
    if (!mounted) return;
    setState(() {
      _c = c;
      _info = info;
      _hasAudio = hasAudio;
      _start = Duration.zero;
      _end = Duration(milliseconds: endMs);
      _ready = true;
    });

    final tmp = await getTemporaryDirectory();
    final dir = Directory('${tmp.path}/thumbs_${DateTime.now().millisecondsSinceEpoch}')
      ..createSync(recursive: true);
    final paths = await FfmpegTools.thumbnails(widget.videoPath, dir.path, 8, totalMs / 1000);
    if (!mounted) return;
    setState(() => _thumbs = paths.map((p) => File(p)).toList());

    await c.seekTo(_start);
    await c.play();
    _schedulePreview();
  }

  void _tick() {
    final c = _c;
    if (c == null || !c.value.isInitialized || _seeking) return;
    final pos = c.value.position;
    if (mounted) setState(() => _pos = pos);
    if (pos >= _end || pos < _start - const Duration(milliseconds: 120)) {
      _seeking = true;
      c.seekTo(_start).then((_) => _seeking = false);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _c?.removeListener(_tick);
    _c?.dispose();
    super.dispose();
  }

  Duration get _duration => _end - _start;
  int get _frames => ((_duration.inMilliseconds / 1000) * _fps).round().clamp(1, 100000);

  /// أبعاد الفيديو زي ما بيتعرض فعلًا (بعد الدوران).
  int get _videoW => _c?.value.size.width.round() ?? _info?.width ?? 1;
  int get _videoH => _c?.value.size.height.round() ?? _info?.height ?? 1;

  ({double dw, double dh, double left, double top, double side}) _geom(double boxW, double boxH) {
    final vw = _videoW.toDouble(), vh = _videoH.toDouble();
    final scale = (boxW / vw).clamp(0.0, boxH / vh);
    final dw = vw * scale, dh = vh * scale;
    final side = _cropSize * (dw < dh ? dw : dh);
    final maxX = dw - side, maxY = dh - side;
    return (dw: dw, dh: dh, left: (maxX / 2) * (1 + _cx), top: (maxY / 2) * (1 + _cy), side: side);
  }

  CropRect _cropFor(double boxW, double boxH) {
    final g = _geom(boxW, boxH);
    return CropRect.fromDisplay(
      left: g.left,
      top: g.top,
      side: g.side,
      displayWidth: g.dw,
      displayHeight: g.dh,
      videoWidth: _videoW,
      videoHeight: _videoH,
    );
  }

  Size _stageSize = const Size(1, 1);

  // المعاينة بقت صورة حقيقية من ffmpeg — مفيش حساب قص للعرض.
  String? _previewPath;
  bool _previewBusy = false;
  Timer? _debounce;
  int _previewSeq = 0;
  int _pvSize = 512; // لو الرسم بطيء بننزل لـ٢٥٦

  /// debounce ٣٠٠ مللي — وكل طلب جديد بيلغي اللي قبله بالرقم التسلسلي.
  void _schedulePreview() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _renderPreview);
  }

  Future<void> _renderPreview() async {
    if (_c == null || _info == null) return;
    final seq = ++_previewSeq;
    final tmp = await getTemporaryDirectory();
    final out = '${tmp.path}/pv_$seq.png';
    if (mounted) setState(() => _previewBusy = true);
    final (path, ms) = await FfmpegTools.previewFrame(
      input: widget.videoPath,
      atMs: _pos.inMilliseconds.clamp(_start.inMilliseconds, _end.inMilliseconds),
      crop: _cropFor(_stageSize.width, _stageSize.height),
      srcWidth: _videoW,
      srcHeight: _videoH,
      outPath: out,
      size: _pvSize,
    );
    if (!mounted || seq != _previewSeq) return; // اتلغى لأن فيه طلب أحدث
    setState(() {
      _previewBusy = false;
      if (path != null) _previewPath = path;
    });
    // إطار واحد أخد أكتر من ٦٠٠ مللي → نصغّر المعاينة ونجرب تاني مرة واحدة
    if (ms > 600 && _pvSize > 256 && seq == _previewSeq) {
      _pvSize = 256;
      _schedulePreview();
    }
  }

  void _setRange(Duration s, Duration e) {
    setState(() {
      _start = s;
      _end = e;
    });
    _schedulePreview();
    if (_pos < _start || _pos > _end) {
      _seeking = true;
      _c?.seekTo(_start).then((_) => _seeking = false);
    }
  }

  Future<void> _generate() async {
    if (_info == null) return;
    setState(() {
      _busy = true;
      _progress = 'بنجهّز الستيكر';
    });
    final tmp = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final webp = '${tmp.path}/st_$stamp.webp';
    final opus = '${tmp.path}/st_$stamp.opus';
    final frame = '${tmp.path}/st_${stamp}_first.png';

    final w = await FfmpegTools.buildSticker(
      input: widget.videoPath,
      startMs: _start.inMilliseconds,
      durationMs: _duration.inMilliseconds,
      crop: _cropFor(_stageSize.width, _stageSize.height),
      srcWidth: _info!.width,
      srcHeight: _info!.height,
      outPath: webp,
      onLog: (m) {
        if (mounted) setState(() => _progress = m);
      },
    );
    if (!mounted) return;
    if (w == null) {
      setState(() {
        _busy = false;
        _progress = '';
      });
      _snack('مقدرناش نطلّع ستيكر بحجم مناسب. جرّب مدة أقصر أو مربع أصغر.');
      return;
    }

    final (firstFrame, _) = await FfmpegTools.previewFrame(
      input: widget.videoPath,
      atMs: _start.inMilliseconds,
      crop: _cropFor(_stageSize.width, _stageSize.height),
      srcWidth: _videoW,
      srcHeight: _videoH,
      outPath: frame,
      size: 512,
    );

    String? soundPath;
    var note = '';
    if (!_hasAudio) {
      note = 'الفيديو ده مفيش فيه صوت، فهيتحفظ ستيكر صامت.';
    } else {
      setState(() => _progress = 'بنعمل الصوت');
      final s = await FfmpegTools.buildSound(
        input: widget.videoPath,
        startMs: _start.inMilliseconds,
        durationMs: _duration.inMilliseconds,
        outPath: opus,
        onLog: (m) {
          if (mounted) setState(() => _progress = m);
        },
      );
      if (!mounted) return;
      if (s == null) {
        note = 'الصوت مش مطابق لشروط واتساب، فهيتحفظ ستيكر صامت.';
      } else {
        soundPath = s;
      }
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _progress = '';
    });
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PreviewScreen(
        webpPath: w,
        framePath: firstFrame,
        opusPath: soundPath,
        durationMs: _duration.inMilliseconds,
        note: note,
      ),
    ));
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: T.ink,
      appBar: AppBar(backgroundColor: T.ink, elevation: 0, title: const Text('قصّ واقتصاص')),
      body: !_ready || _c == null
          ? const Center(child: CircularProgressIndicator(color: T.red))
          : Column(children: [Expanded(child: _stage()), _controls()]),
    );
  }

  Widget _stage() {
    return LayoutBuilder(builder: (ctx, box) {
      final g = _geom(box.maxWidth, box.maxHeight);
      _stageSize = Size(box.maxWidth, box.maxHeight);
      final maxX = g.dw - g.side, maxY = g.dh - g.side;
      return Column(
        children: [
          Expanded(
            child: Center(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: g.dw,
                    height: g.dh,
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: SizedBox(
                        width: _c!.value.size.width,
                        height: _c!.value.size.height,
                        child: VideoPlayer(_c!),
                      ),
                    ),
                  ),
                  Positioned(
                    left: g.left.clamp(0.0, maxX < 0 ? 0.0 : maxX),
                    top: g.top.clamp(0.0, maxY < 0 ? 0.0 : maxY),
                    child: GestureDetector(
                      onPanUpdate: (d) {
                        setState(() {
                          if (maxX > 1) _cx = (_cx + 2 * d.delta.dx / maxX).clamp(-1.0, 1.0);
                          if (maxY > 1) _cy = (_cy + 2 * d.delta.dy / maxY).clamp(-1.0, 1.0);
                        });
                        _schedulePreview();
                      },
                      child: Container(
                        width: g.side,
                        height: g.side,
                        decoration: BoxDecoration(border: Border.all(color: T.red, width: 2.5)),
                        child: const Align(
                          alignment: Alignment.topRight,
                          child: Padding(
                            padding: EdgeInsets.all(6),
                            child: Icon(Icons.open_with, color: T.red, size: 18),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          _livePreview(g.dw, g.dh, g.left, g.top, g.side),
        ],
      );
    });
  }

  /// المعاينة = إطار حقيقي من ffmpeg بنفس أمر القص. مفيش رسم ولا حساب قص هنا.
  Widget _livePreview(double dw, double dh, double left, double top, double side) {
    const p = 104.0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: p,
              height: p,
              color: const Color(0xFF2A211E),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_previewPath != null)
                    Image.file(
                      File(_previewPath!),
                      key: ValueKey(_previewPath),
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      errorBuilder: (_, __, ___) => const SizedBox(),
                    ),
                  if (_previewBusy)
                    const Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: T.red),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('معاينة الستيكر',
                    style: TextStyle(color: T.beige, fontWeight: FontWeight.w800, fontSize: 14)),
                const SizedBox(height: 3),
                Text(
                    '٥١٢×٥١٢ · ${(_duration.inMilliseconds / 1000).toStringAsFixed(1)} ث · $_frames إطار',
                    style: T.onDarkSmall),
                const SizedBox(height: 2),
                Row(children: [
                  Icon(_hasAudio ? Icons.volume_up : Icons.volume_off,
                      size: 13, color: _hasAudio ? T.beige : T.red),
                  const SizedBox(width: 4),
                  Flexible(child: Text(_hasAudio ? 'فيه صوت' : 'صامت', style: T.onDarkSmall)),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _t(double seconds) => seconds.toStringAsFixed(1);

  Widget _controls() {
    final over = _duration.inMilliseconds >= _maxMs;
    return Container(
      decoration: const BoxDecoration(
        color: T.beige,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(child: Text('المقطع', style: T.h2)),
            Text('${_t(_duration.inMilliseconds / 1000)}ث / ١٠ث', style: T.num),
          ]),
          const SizedBox(height: 8),
          SizedBox(
            height: 56,
            child: _thumbs.isEmpty
                ? Container(
                    decoration:
                        BoxDecoration(color: T.ink2, borderRadius: BorderRadius.circular(8)),
                    child: const Center(
                        child: Text('بنحمّل المصغّرات…', style: T.onDarkSmall)),
                  )
                : TrimBar(
                    thumbs: _thumbs,
                    total: Duration(milliseconds: _info?.durationMs ?? 1),
                    start: _start,
                    end: _end,
                    position: _pos,
                    maxDuration: const Duration(milliseconds: _maxMs),
                    onChanged: _setRange,
                  ),
          ),
          const SizedBox(height: 6),
          Row(children: [
            Text('من ${_t(_start.inMilliseconds / 1000)} إلى ${_t(_end.inMilliseconds / 1000)}',
                style: T.small),
            const Spacer(),
            if (over)
              const Text('الحد الأقصى ١٠ ثواني',
                  style: TextStyle(fontSize: 12, color: T.red, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: SoftButton('ابدأ من هنا', icon: Icons.first_page, onTap: () {
                final s = _pos;
                var e = _end;
                if (e <= s) e = s + const Duration(seconds: 1);
                if (e - s > const Duration(milliseconds: _maxMs)) {
                  e = s + const Duration(milliseconds: _maxMs);
                }
                _setRange(s, e);
              }),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SoftButton('اقف لحد هنا', icon: Icons.last_page, onTap: () {
                final e = _pos;
                var s = _start;
                if (e <= s) s = e - const Duration(seconds: 1);
                if (s < Duration.zero) s = Duration.zero;
                if (e - s > const Duration(milliseconds: _maxMs)) {
                  s = e - const Duration(milliseconds: _maxMs);
                }
                _setRange(s, e);
              }),
            ),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: SoftButton(
                _c!.value.isPlaying ? 'وقّف' : 'شغّل المقطع',
                icon: _c!.value.isPlaying ? Icons.pause : Icons.play_arrow,
                onTap: () {
                  setState(() {
                    if (_c!.value.isPlaying) {
                      _c!.pause();
                    } else {
                      _c!.seekTo(_start);
                      _c!.play();
                    }
                  });
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SoftButton(
                _muted ? 'الصوت مقفول' : 'اسمع الصوت',
                icon: _muted ? Icons.volume_off : Icons.volume_up,
                onTap: () {
                  setState(() => _muted = !_muted);
                  _c!.setVolume(_muted ? 0 : 1);
                },
              ),
            ),
          ]),
          InkWell(
            onTap: () => setState(() => _advanced = !_advanced),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Icon(_advanced ? Icons.expand_less : Icons.expand_more, size: 18, color: T.muted),
                const SizedBox(width: 4),
                const Text('متقدم', style: T.small),
              ]),
            ),
          ),
          if (_advanced)
            Row(children: [
              const Expanded(child: Text('حجم المربع', style: T.h2)),
              Expanded(
                child: Slider(
                  value: _cropSize,
                  min: 0.35,
                  max: 1,
                  onChanged: (v) {
                    setState(() => _cropSize = v);
                    _schedulePreview();
                  },
                ),
              ),
            ]),
          const SizedBox(height: 6),
          RedButton(_busy ? (_progress.isEmpty ? 'بنشتغل' : _progress) : 'التالي',
              busy: _busy, onTap: _busy ? null : _generate),
        ],
      ),
    );
  }
}



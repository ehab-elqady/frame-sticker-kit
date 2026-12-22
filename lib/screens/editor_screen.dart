import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import '../crop.dart';
import '../ffmpeg_tools.dart';
import '../theme.dart';
import 'preview_screen.dart';

/// شاشة التحرير: معاينة حيّة جنب الفيديو — نفس اللي هيطلع بالظبط.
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

  double _startMs = 0;
  double _endMs = 0;
  double _cropSize = 1.0;
  double _cx = 0.0;
  double _cy = 0.0;

  static const _fps = 15;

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
    c.setLooping(false);
    c.addListener(_tick);
    if (!mounted) return;
    setState(() {
      _c = c;
      _info = info;
      _hasAudio = hasAudio;
      final total = (info?.durationMs ?? c.value.duration.inMilliseconds).toDouble();
      _endMs = total > Wa.maxSeconds * 1000 ? Wa.maxSeconds * 1000.0 : total;
      _ready = true;
    });
    await c.seekTo(Duration.zero);
    await c.play();
  }

  void _tick() {
    final c = _c;
    if (c == null || !c.value.isInitialized) return;
    final pos = c.value.position.inMilliseconds.toDouble();
    if (pos > _endMs) {
      c.seekTo(Duration(milliseconds: _startMs.round()));
    }
  }

  @override
  void dispose() {
    _c?.removeListener(_tick);
    _c?.dispose();
    super.dispose();
  }

  // هندسة المعاينة الحالية — نفس القيم بترسم المربع وبتتحول لمستطيل القص.
  ({double dw, double dh, double left, double top, double side}) _geom(
      double boxW, double boxH) {
    final vw = (_info?.width ?? 1).toDouble(), vh = (_info?.height ?? 1).toDouble();
    final scale = (boxW / vw).clamp(0.0, boxH / vh);
    final dw = vw * scale, dh = vh * scale;
    final side = _cropSize * (dw < dh ? dw : dh);
    final maxX = dw - side, maxY = dh - side;
    final left = (maxX / 2) * (1 + _cx);
    final top = (maxY / 2) * (1 + _cy);
    return (dw: dw, dh: dh, left: left, top: top, side: side);
  }

  CropRect _cropFor(double boxW, double boxH) {
    final g = _geom(boxW, boxH);
    return CropRect.fromDisplay(
        left: g.left, top: g.top, side: g.side, displayWidth: g.dw, displayHeight: g.dh);
  }

  Size _lastStage = const Size(1, 1);

  int get _durationMs => (_endMs - _startMs).round();
  int get _frames => ((_durationMs / 1000) * _fps).round().clamp(1, 100000);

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

    final w = await FfmpegTools.buildSticker(
      input: widget.videoPath,
      startMs: _startMs.round(),
      durationMs: _durationMs,
      crop: _cropFor(_lastStage.width, _lastStage.height),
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

    String? soundPath;
    var note = '';
    if (!_hasAudio) {
      note = 'الفيديو ده مفيش فيه صوت، فهيتحفظ ستيكر صامت.';
    } else {
      setState(() => _progress = 'بنعمل الصوت');
      final s = await FfmpegTools.buildSound(
        input: widget.videoPath,
        startMs: _startMs.round(),
        durationMs: _durationMs,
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
        opusPath: soundPath,
        durationMs: _durationMs,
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
          : Column(children: [Expanded(child: _stage()), _sheet()]),
    );
  }

  Widget _stage() {
    return LayoutBuilder(builder: (ctx, box) {
      final g = _geom(box.maxWidth, box.maxHeight);
      _lastStage = Size(box.maxWidth, box.maxHeight);
      final maxX = g.dw - g.side, maxY = g.dh - g.side;
      final left = g.left, top = g.top, side = g.side;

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
                    left: left.clamp(0.0, maxX < 0 ? 0.0 : maxX),
                    top: top.clamp(0.0, maxY < 0 ? 0.0 : maxY),
                    child: GestureDetector(
                      onPanUpdate: (d) {
                        setState(() {
                          if (maxX > 1) _cx = (_cx + 2 * d.delta.dx / maxX).clamp(-1.0, 1.0);
                          if (maxY > 1) _cy = (_cy + 2 * d.delta.dy / maxY).clamp(-1.0, 1.0);
                        });
                      },
                      child: Container(
                        width: side,
                        height: side,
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
          _livePreview(g.dw, g.dh, left, top, side),
        ],
      );
    });
  }

  Widget _livePreview(double dw, double dh, double left, double top, double side) {
    const p = 108.0;
    final k = side <= 0 ? 1.0 : p / side;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
      color: T.ink,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: p,
              height: p,
              child: CustomPaint(
                painter: _CheckerPainter(),
                child: ClipRect(
                  child: Transform.scale(
                    scale: k,
                    alignment: Alignment.topLeft,
                    child: Transform.translate(
                      offset: Offset(-left, -top),
                      child: SizedBox(
                        width: dw,
                        height: dh,
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: SizedBox(
                            width: _c!.value.size.width,
                            height: _c!.value.size.height,
                            child: VideoPlayer(_c!),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('معاينة الستيكر',
                    style: TextStyle(color: T.beige, fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 4),
                Text('٥١٢×٥١٢ · ${(_durationMs / 1000).toStringAsFixed(1)} ث · $_frames إطار',
                    style: T.onDarkSmall),
                const SizedBox(height: 2),
                Row(children: [
                  Icon(_hasAudio ? Icons.volume_up : Icons.volume_off,
                      size: 14, color: _hasAudio ? T.beige : T.red),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(_hasAudio ? 'فيه صوت' : 'صامت (مفيش صوت في الفيديو)',
                        style: T.onDarkSmall),
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sheet() {
    final total = (_info?.durationMs ?? 1).toDouble();
    final maxEnd = total < Wa.maxSeconds * 1000 ? total : Wa.maxSeconds * 1000.0;
    final hi = total <= 0 ? 1.0 : total;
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
            const Expanded(child: Text('المدة', style: T.h2)),
            Text('${(_durationMs / 1000).toStringAsFixed(1)} / ${Wa.maxSeconds} ث', style: T.num),
          ]),
          RangeSlider(
            values: RangeValues(_startMs.clamp(0, maxEnd), _endMs.clamp(_startMs + 200, maxEnd)),
            min: 0,
            max: hi,
            onChanged: (v) {
              var s = v.start, e = v.end;
              if (e - s > Wa.maxSeconds * 1000) e = s + Wa.maxSeconds * 1000;
              setState(() {
                _startMs = s;
                _endMs = e.clamp(0, maxEnd);
              });
              final pos = _c!.value.position.inMilliseconds.toDouble();
              if (pos < _startMs || pos > _endMs) {
                _c!.seekTo(Duration(milliseconds: _startMs.round()));
              }
            },
          ),
          Row(children: [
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
            const SizedBox(width: 10),
            Expanded(
              child: SoftButton(
                _c!.value.isPlaying ? 'وقّف' : 'شغّل',
                icon: _c!.value.isPlaying ? Icons.pause : Icons.play_arrow,
                onTap: () {
                  setState(() {
                    if (_c!.value.isPlaying) {
                      _c!.pause();
                    } else {
                      _c!.play();
                    }
                  });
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
                  onChanged: (v) => setState(() => _cropSize = v),
                ),
              ),
            ]),
          const SizedBox(height: 8),
          RedButton(_busy ? (_progress.isEmpty ? 'بنشتغل' : _progress) : 'التالي',
              busy: _busy, onTap: _busy ? null : _generate),
        ],
      ),
    );
  }
}

class _CheckerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final a = Paint()..color = const Color(0xFF2A211E);
    final b = Paint()..color = const Color(0xFF3A2E29);
    const cell = 10.0;
    for (var y = 0; y * cell < size.height; y++) {
      for (var x = 0; x * cell < size.width; x++) {
        canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), (x + y) % 2 == 0 ? a : b);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import '../ffmpeg_tools.dart';
import '../theme.dart';
import 'preview_screen.dart';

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
  bool _muted = false;
  bool _busy = false;
  String _progress = '';

  double _startMs = 0;
  double _endMs = 0;
  double _cropSize = 1.0;
  double _cx = 0.0;
  double _cy = 0.0;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final info = await FfmpegTools.probe(widget.videoPath);
    final c = VideoPlayerController.file(File(widget.videoPath));
    await c.initialize();
    c.setLooping(true);
    if (!mounted) return;
    setState(() {
      _c = c;
      _info = info;
      final total = (info?.durationMs ?? c.value.duration.inMilliseconds).toDouble();
      _endMs = total > Wa.maxSeconds * 1000 ? Wa.maxSeconds * 1000.0 : total;
      _ready = true;
    });
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  int get _durationMs => (_endMs - _startMs).round();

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
      cropX: _cx,
      cropY: _cy,
      cropSize: _cropSize,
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
    final hasAudio = await FfmpegTools.hasAudio(widget.videoPath);
    if (!hasAudio) {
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
        note = 'الصوت مش مطابق لشروط واتساب، فهيتحفظ ستيكر صامت بدون صوت.';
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
      final vw = (_info?.width ?? 1).toDouble(), vh = (_info?.height ?? 1).toDouble();
      final scale = (box.maxWidth / vw).clamp(0.0, box.maxHeight / vh);
      final dw = vw * scale, dh = vh * scale;
      final side = _cropSize * (dw < dh ? dw : dh);
      final maxX = dw - side, maxY = dh - side;
      final left = (maxX / 2) * (1 + _cx);
      final top = (maxY / 2) * (1 + _cy);
      return Center(
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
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
      );
    });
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
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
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
            },
          ),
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
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: SoftButton(
                _muted ? 'الصوت مقفول' : 'معاينة بالصوت',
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
          const SizedBox(height: 12),
          RedButton(_busy ? (_progress.isEmpty ? 'بنشتغل' : _progress) : 'التالي',
              busy: _busy, onTap: _busy ? null : _generate),
        ],
      ),
    );
  }
}

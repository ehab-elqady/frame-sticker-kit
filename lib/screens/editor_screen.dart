import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import '../app_info.dart';
import '../crop.dart';
import '../models.dart';
import '../segments.dart';
import '../fixed_text.dart';
import '../ffmpeg_tools.dart';
import '../i18n.dart';
import '../logo_stamp.dart';
import '../text_overlay.dart';
import '../text_png.dart';
import '../theme.dart';
import '../widgets/sticker_result.dart';
import '../widgets/text_layer.dart';
import '../widgets/text_panel.dart';
import '../widgets/trim_bar.dart';
import 'save_sheet.dart';

/// محرر بسيط: فيديو فوق، شريط زمني بمصغّرات ومقبضين تحت، وزرار واحد للتالي.
class EditorScreen extends StatefulWidget {
  const EditorScreen(
      {super.key, this.videoPath, this.imagePath, this.testSave, this.testVideoStill, this.testThumbs})
      : assert(videoPath != null || imagePath != null);

  /// فيديو (ستيكر متحرك) أو صورة (ستيكر ثابت) — واحد منهم على الأقل.
  final String? videoPath;
  final String? imagePath;

  /// الصورة الثابتة بتتحوّل ستيكر ثابت من غير صوت.
  bool get isImage => imagePath != null;

  /// للاختبار بس: صورة بتحل مكان مشغّل الفيديو (المشغّل مش متاح في التست)،
  /// ومصغّرات جاهزة بدل ما ffmpeg يولّدها. الشكل نفسه هو شاشة الفيديو الحقيقية.
  final String? testVideoStill;
  final List<String>? testThumbs;

  /// للاختبار بس: بيدوس «حفظ» فيولّد نتيجة وهمية من غير فيديو ولا ffmpeg.
  final Future<({String webp, String? frame, String? opus, int ms, String note})> Function()? testSave;

  @override
  State<EditorScreen> createState() => EditorScreenState();
}

class EditorScreenState extends State<EditorScreen> {
  bool get _isImage => widget.isImage;
  String get _path => widget.imagePath ?? widget.videoPath!;

  VideoPlayerController? _c;
  MediaInfo? _info;
  bool _ready = false;
  bool _hasAudio = false;
  bool _busy = false;
  String _progress = '';

  // كل الشاشات جوه نفس الـScaffold: تعديل ← نتيجة ← حفظ ← تم. مفيش Navigator.push خالص.
  String _mode = 'edit';
  ({String webp, String? frame, String? opus, int ms, String note})? _res;
  String _savedMsg = '';

  List<File> _thumbs = const [];
  Duration _start = Duration.zero;
  Duration _end = Duration.zero;
  // بند ٤: فترات مستبعدة (نطاقات، مش إطار بإطار).
  final List<Range> _excluded = [];
  // بند ٥: مصدر الصوت — صوت الفيديو / ملف تاني / بدون.
  String _soundSrc = 'video';
  String? _soundFile;
  // بند ٦: آخر حزمة/ستيكر اتحفظوا من نفس المقطع في الجلسة دي.
  Pack? _lastPack;
  String? _lastStickerId;
  Duration? _exFrom;
  Duration _pos = Duration.zero;
  bool _seeking = false;

  double _cropSize = 1.0;
  double _cx = 0.0;
  double _cy = 0.0;
  /// قص حر: مستطيل بنسبة يختارها المستخدم، وممكن يخرج بره الفيديو (حشو شفاف).
  bool _free = false;
  double _aspect = 1.0; // العرض ÷ الارتفاع

  // نصوص الستيكر: لحد ٣، كل واحد لونه وحجمه وحدوده وموضعه.
  final List<StickerText> _texts = [];
  int _sel = -1;
  bool _showText = false;
  /// طبقة النص كصورة شفافة — نفس البكسلات في المعاينة والتصدير.
  ui.Image? _textImg;
  Offset? _gStartPos;
  double? _gStartSize;
  Offset _gAccum = Offset.zero;
  final TextEditingController _textCtrl = TextEditingController();

  /// ألوان النص المتاحة — نفس باليت التصميم.

  static const _maxMs = 10000;

  /// النصوص الحالية — للاختبارات والتشخيص.
  List<StickerText> get texts => List.unmodifiable(_texts);

  /// أيقونة الشعار (بتتحمّل مرة واحدة من الأصول).
  ui.Image? _logoIcon;

  /// طبقة الشعار: بترسم في نفس صورة النص اللي ffmpeg بيركّبها،
  /// في الركن المقابل لموضع النص الثابت. مفيش شعار = مفيش طبقة.
  void Function(Canvas canvas, Size size)? get _logoLayer {
    if (!AppInfo.i.logoOn) return null;
    final icon = _logoIcon;
    if (icon == null) return null;
    final corner = LogoStamp.cornerFor(FixedText.i.pos);
    return (c, s) => LogoStamp.paint(c, s, icon: icon, corner: corner);
  }

  @override
  void initState() {
    super.initState();
    // الشعار: بنحمّل أيقونة التطبيق في الخلفية؛ لو فشلت الستيكر بيتعمل من غيرها.
    LogoStamp.loadIcon().then((img) {
      if (mounted && img != null) setState(() => _logoIcon = img);
    });
    // النص الثابت بيتحط على الستيكر الجديد بس، هنا عند الإنشاء — مش على القديم.
    final fx = FixedText.i.toStickerText();
    if (fx != null) _texts.add(fx);
    if (widget.testSave != null) {
      _ready = true; // مسار اختبار: مفيش فيديو
      return;
    }
    _init();
  }

  /// الاختبار بيدوس الزرار ده — وبيمشي على نفس مسار الحفظ الحقيقي بعد التوليد.
  Future<void> _testTapSave() async {
    final r = await widget.testSave!();
    if (!mounted) return;
    setState(() {
      _res = r;
      _mode = 'result';
    });
  }

  Future<void> _init() async {
    if (widget.testVideoStill != null) {
      // مسار التست: نفس شاشة الفيديو، بس بصورة ثابتة ومصغّرات جاهزة.
      setState(() {
        _info = MediaInfo(9000, 720, 1280);
        _ready = true;
        _hasAudio = true;
        _start = Duration.zero;
        _end = const Duration(milliseconds: 9000);
        _thumbs = (widget.testThumbs ?? const <String>[]).map((p) => File(p)).toList();
      });
      return;
    }
    if (_isImage) {
      final info = await FfmpegTools.probe(_path);
      if (!mounted) return;
      setState(() {
        _info = info;
        _ready = true;
        _hasAudio = false;
        _start = Duration.zero;
        _end = const Duration(milliseconds: 1);
      });
      _schedulePreview();
      return;
    }
    final info = await FfmpegTools.probe(_path);
    final hasAudio = await FfmpegTools.hasAudio(_path);
    final c = VideoPlayerController.file(File(_path));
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
    final paths = await FfmpegTools.thumbnails(_path, dir.path, 8, totalMs / 1000);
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
    _textCtrl.dispose();
    _c?.removeListener(_tick);
    _c?.dispose();
    super.dispose();
  }

  Duration get _duration => _end - _start;

  /// أبعاد الفيديو زي ما بيتعرض فعلًا (بعد الدوران).
  int get _videoW => _c?.value.size.width.round() ?? _info?.width ?? 1;
  int get _videoH => _c?.value.size.height.round() ?? _info?.height ?? 1;

  /// مستطيل القص على الشاشة (بكسل عرض) — أساس واحد للمعاينة والتصدير.
  ({double dw, double dh, double left, double top, double w, double h}) _geom(
      double boxW, double boxH) {
    final vw = _videoW.toDouble(), vh = _videoH.toDouble();
    final scale = (boxW / vw).clamp(0.0, boxH / vh);
    final dw = vw * scale, dh = vh * scale;
    final base = _cropSize * (dw < dh ? dw : dh);
    final a = _free ? _aspect : 1.0;
    final w = a >= 1 ? base * a : base;
    final h = a >= 1 ? base : base / a;
    // المركز حر: يقدر يطلع بره حدود الفيديو، والباقي حشو شفاف.
    final left = dw / 2 + _cx * dw / 2 - w / 2;
    final top = dh / 2 + _cy * dh / 2 - h / 2;
    return (dw: dw, dh: dh, left: left, top: top, w: w, h: h);
  }

  /// نفس المستطيل لكن بإحداثيات المصدر — ده اللي ffmpeg بياخده حرفيًا.
  CropBox _cropFor(double boxW, double boxH) {
    final g = _geom(boxW, boxH);
    int px(double v, double shown, int src) => (v / shown * src).round();
    return CropBox(
      x: px(g.left, g.dw, _videoW),
      y: px(g.top, g.dh, _videoH),
      w: math.max(2, px(g.w, g.dw, _videoW)),
      h: math.max(2, px(g.h, g.dh, _videoH)),
    );
  }

  Size _stageSize = const Size(1, 1);

  // المعاينة حيّة على الشاشة (نفس الـCropRect بيتقص عليها) — مفيش إطار ffmpeg دوري.
  void _schedulePreview() {}

  /// بند ٤: تحديد نطاق للاستبعاد من مكان المؤشر. ضغطة أولى = البداية،
  /// التانية = النهاية. الفترة بتتحسب من الدالة النقيّة اللي التصدير بيستخدمها.
  void _markExclude() {
    setState(() {
      if (_exFrom == null) {
        _exFrom = _pos;
        return;
      }
      final a = _exFrom!;
      final b = _pos;
      _exFrom = null;
      final from = a < b ? a : b;
      final to = a < b ? b : a;
      if (to - from < const Duration(milliseconds: 120)) return;
      _excluded.add((fromMs: from.inMilliseconds, toMs: to.inMilliseconds));
      _excluded.sort((x, y) => x.fromMs.compareTo(y.fromMs));
    });
  }

  /// بند ٥: اختيار ملف صوت من برّه. بيتكرر لو أقصر من المقطع.
  Future<void> _pickSound() async {
    final picked = await FilePicker.pickFile(type: FileType.audio);
    if (picked?.path == null) return;
    setState(() {
      _soundFile = picked!.path;
      _soundSrc = 'file';
    });
  }

  Widget _soundRow() {
    final p = Pal.of(context);
    Widget chip(String id, String label, VoidCallback onTap) {
      final on = _soundSrc == id;
      return Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: SizedBox(
          height: 34,
          child: OutlinedButton(
            onPressed: onTap,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              side: BorderSide(color: on ? p.accent : p.muted),
              backgroundColor: on ? p.pill : null,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999)),
            ),
            child: Text(label,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: on ? FontWeight.w800 : FontWeight.w500,
                    color: on ? p.accentOnPill : p.muted)),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        Text(tr('sound_src'), style: TextStyle(fontSize: 12, color: p.muted)),
        const SizedBox(width: 8),
        chip('video', tr('sound_from_video'), () => setState(() {
              _soundSrc = 'video';
              _soundFile = null;
            })),
        chip('file', tr('sound_from_file'), _pickSound),
        chip('none', tr('sound_none'), () => setState(() {
              _soundSrc = 'none';
              _soundFile = null;
            })),
        if (_soundSrc == 'file' && _soundFile != null)
          Text(File(_soundFile!).uri.pathSegments.last,
              style: TextStyle(fontSize: 11, color: p.muted)),
      ]),
    );
  }

  Widget _excludeRow() {
    final p = Pal.of(context);
    final kept = keptDurationMs(keepSegments(
        startMs: _start.inMilliseconds,
        endMs: _end.inMilliseconds,
        excluded: _excluded));
    return Row(children: [
      SizedBox(
        height: 34,
        child: OutlinedButton.icon(
          onPressed: _markExclude,
          icon: FaIcon(_exFrom == null ? FontAwesomeIcons.scissors : FontAwesomeIcons.check,
              size: 16, color: _exFrom == null ? p.muted : p.accentOnPill),
          label: Text(_exFrom == null ? tr('exclude') : tr('exclude_end'),
              style: TextStyle(
                  fontSize: 12,
                  color: _exFrom == null ? p.muted : p.accentOnPill,
                  fontWeight: FontWeight.w700)),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            side: BorderSide(color: _exFrom == null ? p.muted : p.accent),
            backgroundColor: _exFrom == null ? null : p.pill,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999)),
          ),
        ),
      ),
      const SizedBox(width: 8),
      if (_excluded.isNotEmpty)
        Text('${tr('excluded_n')} ${_excluded.length} · ${_t(kept / 1000)} ${tr('seconds')}',
            style: TextStyle(fontSize: 12, color: p.muted)),
      const Spacer(),
      if (_excluded.isNotEmpty)
        TextButton(
          onPressed: () => setState(() {
            _excluded.clear();
            _exFrom = null;
          }),
          child: Text(tr('clear_exclude'),
              style: TextStyle(fontSize: 12, color: p.muted)),
        ),
    ]);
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

  /// ستيكر ثابت من صورة: قص مربع + النصوص، من غير صوت.
  Future<void> _generateImage() async {
    setState(() {
      _busy = true;
      _progress = tr('preparing');
    });
    final tmp = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final webp = '${tmp.path}/img_$stamp.webp';
    final overlay = await TextOverlay.pngFile(_texts, '${tmp.path}/txt_$stamp.png',
        extra: _logoLayer);
    final w = await FfmpegTools.buildImageSticker(
      input: _path,
      crop: _cropFor(_stageSize.width, _stageSize.height),
      outPath: webp,
      overlayPath: overlay,
      onLog: (m) {
        if (mounted) setState(() => _progress = m);
      },
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _progress = '';
    });
    if (w == null) {
      _snack(tr('image_failed'));
      return;
    }
    setState(() {
      _res = (webp: w, frame: w, opus: null, ms: 0, note: tr('still_note'));
      _mode = 'result';
    });
  }

  /// مسار «حفظ كصورة»: PNG بالمقاس الحر (أطول ضلع ١٢٨٠) وبشفافية لو فيه حشو.
  Future<void> _generatePng() async {
    setState(() {
      _busy = true;
      _progress = 'بنصدّر PNG';
    });
    final tmp = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final box = _cropFor(_stageSize.width, _stageSize.height);
    final size = FfmpegTools.freePngSize(box);
    final overlay =
        await TextOverlay.pngFile(_texts, '${tmp.path}/txt_$stamp.png',
            w: size.w, h: size.h, extra: _logoLayer);
    final out = await FfmpegTools.exportFreePng(
      input: _path,
      crop: box,
      outPath: '${tmp.path}/png_$stamp.png',
      overlayPath: overlay,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _progress = '';
    });
    if (out == null) {
      _snack('تصدير الصورة فشل');
      return;
    }
    final kb = (File(out).lengthSync() / 1024).round();
    _snack('اتحفظ PNG ${size.w} في ${size.h} · $kb ك.ب');
  }

  Future<void> _generate() async {
    if (_isImage) return _generateImage();
    if (_info == null) return;
    setState(() {
      _busy = true;
      _progress = tr('preparing');
    });
    final tmp = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final webp = '${tmp.path}/st_$stamp.webp';
    final opus = '${tmp.path}/st_$stamp.opus';
    final frame = '${tmp.path}/st_${stamp}_first.png';

    final w = await FfmpegTools.buildSticker(
      input: _path,
      startMs: _start.inMilliseconds,
      durationMs: _duration.inMilliseconds,
      crop: _cropFor(_stageSize.width, _stageSize.height),
      srcWidth: _videoW,
      srcHeight: _videoH,
      outPath: webp,
      exclude: _excluded,
      overlayPath: await TextOverlay.pngFile(_texts, '${tmp.path}/txt_$stamp.png',
          extra: _logoLayer),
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
      input: _path,
      atMs: _start.inMilliseconds,
      crop: _cropFor(_stageSize.width, _stageSize.height),
      srcWidth: _videoW,
      srcHeight: _videoH,
      outPath: frame,
    );

    String? soundPath;
    var note = '';
    final keptMs = keptDurationMs(keepSegments(
        startMs: _start.inMilliseconds,
        endMs: _end.inMilliseconds,
        excluded: _excluded));
    if (_soundSrc == 'none') {
      note = 'هيتحفظ ستيكر بدون صوت.';
    } else if (_soundSrc == 'file' && _soundFile == null) {
      note = 'مفيش ملف صوت متحدد، فهيتحفظ ستيكر صامت.';
    } else if (_soundSrc == 'video' && !_hasAudio) {
      note = 'الفيديو ده مفيش فيه صوت، فهيتحفظ ستيكر صامت.';
    } else {
      setState(() => _progress = tr('sound_step'));
      final fromFile = _soundSrc == 'file';
      final s = await FfmpegTools.buildSound(
        input: fromFile ? _soundFile! : _path,
        startMs: fromFile ? 0 : _start.inMilliseconds,
        durationMs: keptMs,
        exclude: fromFile ? const [] : _excluded,
        loop: fromFile,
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
      _res = (
        webp: w,
        frame: firstFrame,
        opus: soundPath,
        ms: keptMs,
        note: note,
      );
      _mode = 'result'; // نفس الشاشة — مفيش تنقّل
    });
  }

  // ——— النصوص ———

  /// بيولّد طبقة النص مرة واحدة، والمعاينة والتصدير بيستخدموا نفس الصورة.
  Future<void> _refreshTextImage() async {
    // نفس نسبة مستطيل القص، عشان النص ميتمدش على المحورين.
    final g = _geom(_stageSize.width, _stageSize.height);
    final h = g.w <= 0 ? 512 : (512 * g.h / g.w).round().clamp(1, 2048);
    final img = await TextOverlay.image(_texts, w: 512, h: h, extra: _logoLayer);
    if (!mounted) return;
    setState(() => _textImg = img);
  }

  void _addText() {
    if (_texts.length >= StickerText.maxCount) return;
    final t = StickerText(
      text: tr('text_default'),
      color: TextPanel.palette[_texts.length % TextPanel.palette.length],
      size: 0.16,
      pos: Offset(0.5, 0.22 + 0.2 * _texts.length),
    );
    setState(() {
      _texts.add(t);
      _sel = _texts.length - 1;
      _textCtrl.text = t.text;
      _textCtrl.selection = TextSelection.collapsed(offset: t.text.length);
    });
    _refreshTextImage();
  }

  void _selectText(int i) {
    setState(() {
      _sel = i;
      _showText = true; // لوحة النص بتتفتح لما تلمس النص، مش ظاهرة دايمًا
      _textCtrl.text = _texts[i].text;
      _textCtrl.selection = TextSelection.collapsed(offset: _texts[i].text.length);
    });
  }

  void _updateSelected(StickerText Function(StickerText) f) {
    if (_sel < 0 || _sel >= _texts.length) return;
    setState(() => _texts[_sel] = f(_texts[_sel]));
    _refreshTextImage();
  }

  void _removeText(int i) {
    setState(() {
      _texts.removeAt(i);
      _sel = _texts.isEmpty ? -1 : (_sel >= _texts.length ? _texts.length - 1 : _sel);
      _textCtrl.text = _sel >= 0 ? _texts[_sel].text : '';
    });
    _refreshTextImage();
  }

  /// سحب بإصبع = تحريك، قرصة بإصبعين = تكبير/تصغير. كله نسبة من مربع الستيكر.
  void _onTextGesture(int i, ScaleUpdateDetails d, double side) {
    final basePos = _gStartPos ?? _texts[i].pos;
    final baseSize = _gStartSize ?? _texts[i].size;
    _gAccum += d.focalPointDelta;
    setState(() {
      _texts[i] = _texts[i].withGesture(
        basePos: basePos,
        baseSize: baseSize,
        scale: d.scale,
        accum: _gAccum,
        side: side,
      );
    });
    _refreshTextImage();
  }

  bool get _playing => _c?.value.isPlaying ?? false;

  void _togglePlay() {
    final c = _c;
    if (c == null) return;
    setState(() {
      if (c.value.isPlaying) {
        c.pause();
      } else {
        if (_pos >= _end) _seekTo(_start);
        c.play();
      }
    });
  }

  void _seekTo(Duration d) {
    final c = _c;
    final clamped = d < _start ? _start : (d > _end ? _end : d);
    setState(() => _pos = clamped);
    c?.seekTo(clamped);
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  /// الباك بيمشي خطوة لورا جوه نفس الشاشة، والحالة بتتحفظ لأنها نفس الـState.
  static String previousMode(String mode) => switch (mode) {
        'save' => 'result',
        'result' => 'edit',
        'saved' => 'edit',
        _ => 'edit',
      };

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final titles = {
      'edit': tr('editor'),
      'result': tr('sticker'),
      'save': tr('packs'),
      'saved': tr('done'),
    };
    return PopScope(
      canPop: _mode == 'edit',
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        setState(() => _mode = previousMode(_mode));
      },
      child: Scaffold(
      backgroundColor: _mode == 'save' ? p.surface : p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        foregroundColor: p.text,
        elevation: 0,
        centerTitle: true,
        title: _mode == 'edit'
            ? null
            : Text(titles[_mode] ?? '',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.text)),
      ),
      body: _body(),
      ),
    );
  }

  Widget _body() {
    switch (_mode) {
      case 'result':
        final r = _res!;
        return StickerResultView(
          webpPath: r.webp,
          framePath: r.frame,
          opusPath: r.opus,
          durationMs: r.ms,
          note: r.note,
          onAddToWhatsApp: () => setState(() => _mode = 'save'),
          onNewPack: () => setState(() => _mode = 'save'),
          onBackToEdit: () => setState(() => _mode = 'edit'),
        );
      case 'save':
        final r = _res!;
        return SaveSheet(
          webpPath: r.webp,
          opusPath: r.opus,
          durationMs: r.ms,
          sameSourcePack: _lastPack,
          sameSourceStickerId: _lastStickerId,
          onCancel: () => setState(() => _mode = 'result'),
          onSaved: (pack) => setState(() {
            _lastPack = pack;
            _lastStickerId = pack.stickers.isEmpty ? null : pack.stickers.last.id;
            _savedMsg = 'تمت الإضافة إلى «${pack.name}» · ${pack.count} ستيكر';
            _mode = 'saved';
          }),
        );
      case 'saved':
        return SafeArea(
          key: const Key('saved-view'),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // بند ٦: معاينة الستيكر بعد الحفظ، مش علامة صح بس.
                if (_res != null)
                  ClipRRect(
                    key: const Key('saved-preview'),
                    borderRadius: BorderRadius.circular(16),
                    child: Image.file(
                      File(_res!.frame ?? _res!.webp),
                      width: 132,
                      height: 132,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.check_circle, color: T.red, size: 64),
                    ),
                  ),
                const SizedBox(height: 14),
                Text(_savedMsg,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: T.beige, fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 22),
                PillPrimary(tr('done'), icon: Icons.home_outlined, onTap: () {
                  // بنقفل المحرر بس. اللي فتحه هو اللي يقفل نفسه — عشان مفيش pop مزدوج
                  // يطلع الرئيسية من الستاك ويسيب المستخدم على شاشة سودا.
                  if (mounted && Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  }
                }),
                const SizedBox(height: 10),
                SoftButton('رجوع للتعديل', dark: true, onTap: () => setState(() => _mode = 'edit')),
              ],
            ),
          ),
        );
      default:
        if (widget.testSave != null) {
          return Center(child: RedButton('حفظ الستيكر', onTap: _testTapSave));
        }
        if (!_ready || (_c == null && !_isImage && widget.testVideoStill == null)) {
          return const Center(child: CircularProgressIndicator(color: T.red));
        }
        return Column(children: [
          // بند تصميم (٢٥/١٢): في وضع الصورة المسرح مربع، فمفيش مساحة سودة
          // فاضية تحته. الفيديو بيفضل ياخد المساحة كلها.
          Expanded(
            child: _isImage
                ? Center(child: AspectRatio(aspectRatio: 1, child: _stage()))
                : _stage(),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.52),
            child: SingleChildScrollView(child: _controls()),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: TextButton.icon(
              key: const Key('export-png'),
              onPressed: _busy ? null : _generatePng,
              icon: const Icon(Icons.image_outlined, size: 18),
              label: const Text('حفظ كصورة PNG'),
              style: TextButton.styleFrom(foregroundColor: Pal.of(context).muted),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: PillPrimary(
              _busy ? (_progress.isEmpty ? tr('working') : _progress) : tr('create'),
              icon: Icons.auto_awesome,
              busy: _busy,
              onTap: _busy ? null : _generate,
            ),
          ),
        ]);
    }
  }

  /// شريحة المدة فوق المسرح — أرقام لاتينية.
  Widget _durationChip() => Container(
        key: const Key('duration-chip'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF111214),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text('${_t(_duration.inMilliseconds / 1000)} ${tr('seconds')}',
            textDirection: TextDirection.ltr,
            style: const TextStyle(
                color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800)),
      );

  /// المسرح = **المعاينة الحقيقية**: المنطقة المقتصوصة نفسها مكبّرة لمقاس الشاشة.
  /// نفس `_cropFor` اللي التصدير بيستخدمها، فمفيش نسختين من المعادلة.
  Widget _stage() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Container(
          color: Pal.darkPal.surface,
          child: LayoutBuilder(builder: (ctx, box) {
            _stageSize = Size(box.maxWidth, box.maxHeight);
            final g = _geom(box.maxWidth, box.maxHeight);
            final k = math.min(box.maxWidth / g.w, box.maxHeight / g.h); // بكسل شاشة لكل بكسل عرض
            final sideW = g.w * k, sideH = g.h * k;
            final vidW = g.dw * k, vidH = g.dh * k;
            return Stack(children: [
              Center(
                child: GestureDetector(
                  key: const Key('stage-preview'),
                  behavior: HitTestBehavior.opaque,
                  onScaleStart: (_) {
                    _gScale = 1;
                  },
                  onScaleUpdate: (d) => _onStageGesture(d, box.maxWidth, box.maxHeight),
                  child: SizedBox(
                    width: sideW,
                    height: sideH,
                    child: ClipRect(
                      child: Stack(children: [
                        Positioned(
                          left: -g.left * k,
                          top: -g.top * k,
                          width: vidW,
                          height: vidH,
                          child: _isImage
                              ? Image.file(File(_path), fit: BoxFit.fill, gaplessPlayback: true)
                              : _c == null
                                  ? Image.file(File(widget.testVideoStill!), fit: BoxFit.fill)
                                  : FittedBox(
                                      fit: BoxFit.fill,
                                      child: SizedBox(
                                        width: _c!.value.size.width,
                                        height: _c!.value.size.height,
                                        child: VideoPlayer(_c!),
                                      ),
                                    ),
                        ),
                        // طبقة النص = نفس الـPNG اللي ffmpeg بيركّبه (مش رسم تاني).
                        if (_textImg != null)
                          Positioned(
                            left: 0,
                            top: 0,
                            width: sideW,
                            height: sideH,
                            child: RawImage(image: _textImg, fit: BoxFit.fill),
                          ),
                        _overlayTexts(math.min(sideW, sideH)),
                      ]),
                    ),
                  ),
                ),
              ),
              // إعادة ضبط القص
              Positioned(
                top: 8,
                left: 8,
                child: IconButton(
                  key: const Key('crop-reset'),
                  tooltip: 'إعادة ضبط',
                  onPressed: () => setState(() {
                    _cropSize = 1;
                    _cx = 0;
                    _cy = 0;
                  }),
                  icon: const Icon(Icons.restart_alt, size: 20, color: Colors.white),
                  style: IconButton.styleFrom(backgroundColor: const Color(0x66000000)),
                ),
              ),
              if (!_isImage)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 12,
                  child: Center(child: _durationChip()),
                ),
            ]);
          }),
        ),
      ),
    );
  }

  /// سحب = تحريك القص · قرصة = تكبير/تصغير — والمعاينة بتتحدّث لحظيًا.
  double _gScale = 1;
  /// تحويل حركة الإصبع لإزاحة مركز القص — طبيعي: تسحب لتحت ⇒ المحتوى ينزل،
  /// يعني المربع يطلع (إشارة سالبة).
  static Offset cropDragDelta(Offset finger, double displayW, double displayH) {
    final dx = displayW > 1 ? 2 * finger.dx / displayW : 0.0;
    final dy = displayH > 1 ? 2 * finger.dy / displayH : 0.0;
    return Offset(dx, -dy);
  }

  void _onStageGesture(ScaleUpdateDetails d, double boxW, double boxH) {
    final g = _geom(boxW, boxH);
    setState(() {
      if (d.pointerCount >= 2 && d.scale > 0 && d.scale != _gScale) {
        final step = d.scale / (_gScale == 0 ? 1 : _gScale);
        _cropSize = (_cropSize * step).clamp(_free ? 0.2 : 0.35, _free ? 2.0 : 1.0);
        _gScale = d.scale;
      }
      final delta = cropDragDelta(d.focalPointDelta, g.dw, g.dh);
      _cx = (_cx + delta.dx).clamp(-1.5, 1.5);
      _cy = (_cy + delta.dy).clamp(-1.5, 1.5);
    });
  }

  /// النصوص مرسومة فوق الفيديو في مربع القص — نفس الحجم النسبي اللي هيتحفظ.
  String _t(double seconds) => seconds.toStringAsFixed(1);

  Widget _overlayTexts(double side) => StickerTextLayer(
        texts: _texts,
        side: side,
        paintText: false, // النص بيتعرض من طبقة الـPNG — هنا بس اللمس والإطار
        accent: Pal.of(context).accent,
        selected: _sel,
        onTap: _selectText,
        onScaleStart: (i) {
          _gStartPos = _texts[i].pos;
          _gStartSize = _texts[i].size;
          _gAccum = Offset.zero;
          _selectText(i);
        },
        onScaleUpdate: (i, d) => _onTextGesture(i, d, side),
      );

  Widget _textPanel() => TextPanel(
        texts: _texts,
        selected: _sel,
        controller: _textCtrl,
        onAdd: _addText,
        onSelect: _selectText,
        onUpdate: (t) => _updateSelected((_) => t),
        onRemove: _removeText,
      );

  /// المعاينة = إطار حقيقي من ffmpeg بنفس أمر القص. مفيش رسم ولا حساب قص هنا.
  /// اللوحة السفلية بالنظام الجديد: شريط المقاطع (للفيديو)، أزرار pill، وزر الإنشاء.
  Widget _controls() {
    final p = Pal.of(context);
    final over = _duration.inMilliseconds >= _maxMs;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!_isImage) ...[
            Row(children: [
              IconButton(
                key: const Key('play-pause'),
                onPressed: _togglePlay,
                icon: FaIcon(_playing ? FontAwesomeIcons.pause : FontAwesomeIcons.play, size: 18),
                color: p.text,
                visualDensity: VisualDensity.compact,
              ),
              Text('${_t(_pos.inMilliseconds / 1000)} / ${_t(_duration.inMilliseconds / 1000)}',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontSize: 13, color: p.muted)),
              const Spacer(),
              if (_pos > _start + const Duration(milliseconds: 1))
                TextButton(
                  key: const Key('seek-start'),
                  onPressed: () => _seekTo(_start),
                  child: const Text('للبداية', style: TextStyle(fontSize: 13)),
                ),
            ]),
            // شريط تنقل رفيع فوق التايم لاين: سحب المؤشر بيفتح اللحظة دي.
            SizedBox(
              height: 16,
              child: LayoutBuilder(
                builder: (ctx, b) => GestureDetector(
                  key: const Key('seek-strip'),
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragUpdate: (d) {
                    final total = _info?.durationMs ?? 1;
                    final ms = (d.localPosition.dx / b.maxWidth).clamp(0.0, 1.0) * total;
                    _seekTo(Duration(milliseconds: ms.round()));
                  },
                  onTapUp: (d) {
                    final total = _info?.durationMs ?? 1;
                    final ms = (d.localPosition.dx / b.maxWidth).clamp(0.0, 1.0) * total;
                    _seekTo(Duration(milliseconds: ms.round()));
                  },
                  child: Center(
                    child: Container(
                      height: 4,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                          color: p.line, borderRadius: BorderRadius.circular(999)),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 58,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: _thumbs.isEmpty
                    ? Container(
                        color: p.surface,
                        child: Center(
                            child: Text(tr('preview'),
                                style: TextStyle(color: p.muted, fontSize: 13))))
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
            ),
            const SizedBox(height: 6),
            Row(children: [
              // اتجاه طبيعي (RTL) — الأرقام لاتينية والعبارة عربية، فمفيش قلب.
              Text(
                  '${tr('from_to')} ${_t(_start.inMilliseconds / 1000)} ${tr('to')} ${_t(_end.inMilliseconds / 1000)}',
                  style: TextStyle(fontSize: 13, color: p.muted)),
              const Spacer(),
              if (over)
                Text(tr('max_10'),
                    style: TextStyle(
                        fontSize: 13,
                        color: p.error,
                        fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 8),
            _excludeRow(),
            const SizedBox(height: 8),
            _soundRow(),
            const SizedBox(height: 10),
          ],
          Row(children: [
            Expanded(
              child: PillButton(tr('zoom'),
                  icon: Icons.search,
                  active: false,
                  onTap: _openAdvanced),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PillButton('${tr('text')} \u2066${_texts.length}/${StickerText.maxCount}\u2069',
                  active: _showText, onTap: () => setState(() => _showText = !_showText)),
            ),
          ]),
          if (_showText) ...[
            const SizedBox(height: 12),
            _textPanel(),
          ],
          const SizedBox(height: 8),
          Text(tr('editor_hint'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: p.muted)),
        ],
      ),
    );
  }

  /// «متقدم»: الضبط الدقيق هنا — التكبير بإصبعين على المسرح هو الأساس.
  Future<void> _openAdvanced() async {
    final p = Pal.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.bg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('متقدم', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.text)),
            const SizedBox(height: 4),
            Text('التكبير بإصبعين على المسرح. الأدوات دي للضبط الدقيق بس.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: p.muted)),
            const SizedBox(height: 10),
            Row(children: [
              Text(tr('box_size'), style: TextStyle(fontSize: 13, color: p.muted)),
              Expanded(
                // اتجاه LTR مقصود: الشيت عربي، والسلايدر في RTL بيقلب المحور
                // فالتكبير يبقى لليسار. المطلوب: الزيادة لليمين = تكبير.
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Slider(
                    key: const Key('box-size'),
                    value: _cropSize.clamp(0.2, 2.0),
                    min: 0.2,
                    max: 2.0,
                    onChanged: (v) {
                      setSheet(() => _cropSize = v);
                      setState(() {});
                    },
                  ),
                ),
              ),
            ]),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _AspectChip(
                key: const Key('free-crop'),
                label: 'حر',
                active: _free,
                onTap: () {
                  setSheet(() {
                    _free = !_free;
                    if (!_free) {
                      _aspect = 1;
                      _cropSize = _cropSize.clamp(0.35, 1.0);
                    }
                  });
                  setState(() {});
                },
              ),
              for (final a in const [1.0, 0.8, 0.5625, 1.7777])
                _AspectChip(
                  label: a == 1
                      ? '1:1'
                      : a == 0.8
                          ? '4:5'
                          : a == 0.5625
                              ? '9:16'
                              : '16:9',
                  active: _free && (_aspect - a).abs() < 0.01,
                  onTap: () {
                    setSheet(() {
                      _free = true;
                      _aspect = a;
                    });
                    setState(() {});
                  },
                ),
            ]),
          ]),
        ),
      ),
    );
  }

}


/// شريحة اختيار نسبة القص.
class _AspectChip extends StatelessWidget {
  const _AspectChip({super.key, required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? p.accent : p.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: active ? p.accent : p.line),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: active ? const Color(0xFF111214) : p.text)),
      ),
    );
  }
}

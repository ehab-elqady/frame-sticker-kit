import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../error_log.dart';
import '../ffmpeg_tools.dart';
import '../models.dart';
import '../store.dart';
import '../text_overlay.dart';
import '../text_png.dart';
import '../theme.dart';
import '../widgets/text_panel.dart';

/// كتابة نص على ستيكر **موجود**: المعاينة هي صورة الستيكر نفسه وعليها النص،
/// والحفظ بيطلّع **نسخة جديدة** — الأصل ما بيتلمسش.
/// أي رفض من الحاجز (حجم/ترميز/مدة) بيتقال للمستخدم بسببه، ومفيش حاجة بتتحفظ.
class StickerTextScreen extends StatefulWidget {
  const StickerTextScreen({super.key, required this.packId, required this.stickerId});

  final String packId;
  final String stickerId;

  @override
  State<StickerTextScreen> createState() => _StickerTextScreenState();
}

class _StickerTextScreenState extends State<StickerTextScreen> {
  final _ctrl = TextEditingController();
  double _size = 0.14;
  int _color = 0xFFFFD84D;
  int _pos = 8;
  bool _busy = false;
  String _err = '';

  Pack? get _pack => Store.i.byId(widget.packId);
  Sticker? get _sticker {
    final p = _pack;
    if (p == null) return null;
    for (final s in p.stickers) {
      if (s.id == widget.stickerId) return s;
    }
    return null;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  StickerText get _text => StickerText(
        text: _ctrl.text,
        color: Color(_color),
        size: _size,
        pos: StickerPositions.of(_pos),
      );

  Future<void> _save() async {
    final pack = _pack;
    final sticker = _sticker;
    if (pack == null || sticker == null) return;
    if (_ctrl.text.trim().isEmpty) {
      setState(() => _err = 'اكتب نص الأول.');
      return;
    }
    setState(() {
      _busy = true;
      _err = '';
    });
    final tmp = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final overlay = await TextOverlay.pngFile([_text], '${tmp.path}/txt_$stamp.png');
    if (overlay == null) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _err = 'مقدرتش أجهّز النص.';
      });
      return;
    }
    final out = '${tmp.path}/stk_$stamp.webp';
    String? reason;
    final made = await FfmpegTools.addTextCopy(
      webpIn: Store.i.stickerFile(pack, sticker).path,
      overlayPath: overlay,
      outPath: out,
      onLog: (m) => reason = m,
    );
    if (made == null) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _err = reason ?? 'مقدرتش أضيف النص على الستيكر ده.';
      });
      return;
    }
    try {
      final copy = await Store.i.copyStickerWithImage(pack, sticker, made);
      if (!mounted) return;
      setState(() => _busy = false);
      if (copy == null) {
        setState(() => _err = 'مقدرتش أحفظ النسخة.');
        return;
      }
      Navigator.of(context).pop(true);
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'StickerTextScreen.save');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _err = 'الحفظ فشل: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final pack = _pack;
    final sticker = _sticker;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        foregroundColor: p.text,
        elevation: 0,
        title: Text('كتابة نص على الستيكر',
            style: TextStyle(color: p.text, fontWeight: FontWeight.w800)),
      ),
      body: pack == null || sticker == null
          ? Center(child: Text('الستيكر مش موجود', style: TextStyle(color: p.muted)))
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                Text('الحفظ بيطلّع نسخة جديدة بالنص — الستيكر الأصلي بيفضل زي ما هو.',
                    style: TextStyle(fontSize: 13, height: 1.45, color: p.muted)),
                Text('المعاينة على فريم واحد من الستيكر.',
                    style: TextStyle(fontSize: 12, color: p.muted)),
                const SizedBox(height: 12),
                Center(child: _preview(p, pack, sticker)),
                const SizedBox(height: 14),
                TextField(
                  key: const Key('st-text'),
                  controller: _ctrl,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(fontSize: 16, color: p.text),
                  decoration: InputDecoration(
                    labelText: 'النص',
                    labelStyle: TextStyle(color: p.muted),
                    filled: true,
                    fillColor: p.surface,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: p.lineStrong),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: p.pill, width: 2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(children: [
                  Text('الحجم',
                      style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Text('${(_size * 100).round()}٪',
                      style: TextStyle(color: p.muted, fontSize: 13)),
                ]),
                Slider(
                  key: const Key('st-size'),
                  value: _size,
                  min: 0.05,
                  max: 0.45,
                  activeColor: p.pill,
                  onChanged: (v) => setState(() => _size = v),
                ),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final c in TextPanel.palette)
                    InkWell(
                      key: Key('st-color-${c.toARGB32().toRadixString(16)}'),
                      onTap: () => setState(() => _color = c.toARGB32()),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: c.toARGB32() == _color ? p.text : p.lineStrong,
                            width: c.toARGB32() == _color ? 3 : 1,
                          ),
                        ),
                      ),
                    ),
                ]),
                const SizedBox(height: 14),
                Text('المكان',
                    style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                _posGrid(p),
                if (_err.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(_err,
                      key: const Key('st-error'),
                      style: TextStyle(color: p.error, fontSize: 13, height: 1.4)),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  height: 56,
                  child: FilledButton(
                    key: const Key('st-save'),
                    style: FilledButton.styleFrom(
                        backgroundColor: p.pill, foregroundColor: p.onPill),
                    onPressed: _busy ? null : _save,
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('حفظ نسخة بالنص',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _preview(Pal p, Pack pack, Sticker sticker) {
    final f = Store.i.stickerFile(pack, sticker);
    return Container(
      key: const Key('st-preview'),
      width: 240,
      height: 240,
      decoration: BoxDecoration(
        color: p.surface2,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.lineStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (f.existsSync())
            Image.file(f, fit: BoxFit.cover)
          else
            Center(child: Text('الصورة مش موجودة', style: TextStyle(color: p.muted))),
          CustomPaint(painter: _PreviewPainter(_text)),
        ],
      ),
    );
  }

  Widget _posGrid(Pal p) {
    return SizedBox(
      width: 156,
      height: 156,
      child: Stack(
        children: [
          for (var i = 0; i < 9; i++)
            Positioned(
              left: (i % 3) * 52.0,
              top: (i ~/ 3) * 52.0,
              child: InkWell(
                key: Key('st-pos-$i'),
                onTap: () => setState(() => _pos = i),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: i == _pos ? p.pill : p.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: i == _pos ? p.pill : p.lineStrong, width: 2),
                  ),
                  child: Icon(Icons.circle,
                      size: 8, color: i == _pos ? p.onPill : p.muted),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// مواضع النص التسعة — نفس شبكة النص الثابت بالظبط.
class StickerPositions {
  StickerPositions._();
  static Offset of(int i) => const [
        Offset(0.18, 0.12), Offset(0.50, 0.12), Offset(0.82, 0.12),
        Offset(0.18, 0.50), Offset(0.50, 0.50), Offset(0.82, 0.50),
        Offset(0.18, 0.88), Offset(0.50, 0.88), Offset(0.82, 0.88),
      ][i.clamp(0, 8)];
}

class _PreviewPainter extends CustomPainter {
  _PreviewPainter(this.text);
  final StickerText text;

  @override
  void paint(Canvas canvas, Size size) => TextOverlay.paint(canvas, size, [text]);

  @override
  bool shouldRepaint(_PreviewPainter old) =>
      old.text.text != text.text ||
      old.text.color != text.color ||
      old.text.size != text.size ||
      old.text.pos != text.pos;
}

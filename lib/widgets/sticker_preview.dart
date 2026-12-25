import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../theme.dart';

/// معاينة كبيرة لستيكر محفوظ + تشغيل صوته لو عنده.
/// الضغطة على أي ستيكر في التطبيق بتفتح دي.
Future<void> showStickerPreview(
  BuildContext context, {
  required String webpPath,
  String? opusPath,
  String title = 'معاينة الستيكر',
}) {
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0xE6000000),
    builder: (_) => StickerPreview(
      webpPath: webpPath,
      opusPath: opusPath,
      title: title,
    ),
  );
}

class StickerPreview extends StatefulWidget {
  const StickerPreview({
    super.key,
    required this.webpPath,
    this.opusPath,
    this.title = 'معاينة الستيكر',
  });

  final String webpPath;
  final String? opusPath;
  final String title;

  @override
  State<StickerPreview> createState() => _StickerPreviewState();
}

class _StickerPreviewState extends State<StickerPreview> {
  AudioPlayer? _player;
  bool _playing = false;

  bool get _hasSound => widget.opusPath != null && File(widget.opusPath!).existsSync();

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _play() async {
    final p = widget.opusPath;
    if (p == null) return;
    setState(() => _playing = true);
    try {
      final player = _player ??= AudioPlayer();
      await player.stop();
      await player.play(DeviceFileSource(p));
      await player.onPlayerComplete.first;
    } catch (_) {
      // الصوت مش مشكلة تمنع المعاينة
    }
    if (mounted) setState(() => _playing = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final side = (MediaQuery.of(context).size.width - 96).clamp(180.0, 420.0);
    return Dialog(
      key: const Key('sticker-preview'),
      backgroundColor: p.bg,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              Expanded(
                child: Text(widget.title,
                    style: TextStyle(
                        color: p.text, fontSize: 16, fontWeight: FontWeight.w800)),
              ),
              IconButton(
                key: const Key('preview-close'),
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close, color: p.muted),
                tooltip: 'إغلاق',
              ),
            ]),
            Container(
              width: side,
              height: side,
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.lineStrong),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.file(
                File(widget.webpPath),
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Icon(Icons.broken_image, color: p.muted),
              ),
            ),
            const SizedBox(height: 14),
            if (_hasSound)
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton.icon(
                  key: const Key('preview-play'),
                  onPressed: _playing ? null : _play,
                  style: FilledButton.styleFrom(
                    backgroundColor: p.pill,
                    foregroundColor: p.onPill,
                    shape: const StadiumBorder(),
                  ),
                  icon: Icon(_playing ? Icons.graphic_eq : Icons.play_arrow, size: 20),
                  label: Text(_playing ? 'بيتشغّل…' : 'شغّل الصوت',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              )
            else
              Text('الستيكر ده من غير صوت',
                  key: const Key('preview-mute'),
                  style: TextStyle(fontSize: 13, color: p.muted)),
          ],
        ),
      ),
    );
  }
}

/// علامة 🔊 صغيرة على أي ستيكر عنده صوت — نفس الشكل في كل الشاشات.
class SoundBadge extends StatelessWidget {
  const SoundBadge({super.key, this.size = 16});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('sound-badge'),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        // خلفية معتمة ثابتة عمدًا: العلامة بتتحط فوق صورة الستيكر نفسها،
        // وصورة الستيكر ممكن تبقى أي لون — فالأبيض/الأسود الثابت هو الوحيد
        // اللي يضمن إن العلامة تبان. مش لون واجهة، ومش داخل audit التباين
        // لأنه أيقونة فوق صورة مش نص فوق خلفية.
        color: const Color(0xCC111214),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Icon(Icons.volume_up, size: size, color: const Color(0xFFFFD84D)),
    );
  }
}

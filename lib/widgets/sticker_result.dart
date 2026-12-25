import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../theme.dart';
import 'sticker_preview.dart';

/// نتيجة الحفظ — بتتعرض جوه نفس الـScaffold بتاع المحرر، مفيش تنقّل لشاشة تانية.
class StickerResultView extends StatefulWidget {
  const StickerResultView({
    super.key,
    required this.webpPath,
    required this.framePath,
    required this.opusPath,
    required this.durationMs,
    required this.note,
    required this.onAddToWhatsApp,
    required this.onNewPack,
    required this.onBackToEdit,
  });

  final String webpPath;
  final String? framePath;
  final String? opusPath;
  final int durationMs;
  final String note;
  final VoidCallback onAddToWhatsApp;
  final VoidCallback onNewPack;
  final VoidCallback onBackToEdit;

  @override
  State<StickerResultView> createState() => _StickerResultViewState();
}

class _StickerResultViewState extends State<StickerResultView> {
  // بنعمل المشغّل وقت الحاجة بس — الستيكر الصامت مش محتاج مشغّل أصلًا.
  AudioPlayer? _player;
  bool _playing = false;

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
      // الصوت مش مشكلة تمنع العرض
    }
    if (mounted) setState(() => _playing = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final side = (MediaQuery.of(context).size.width - 120).clamp(140.0, 260.0);
    return SafeArea(
      key: const Key('result-view'),
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Text('الستيكر جاهز',
                      style: TextStyle(color: p.text, fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  GestureDetector(
                    key: const Key('result-preview-tap'),
                    onTap: () => showStickerPreview(
                      context,
                      webpPath: widget.webpPath,
                      opusPath: widget.opusPath,
                      title: 'معاينة الستيكر',
                    ),
                    child: Stack(children: [
                      Container(
                        width: side,
                        height: side,
                        decoration: BoxDecoration(
                          color: p.surface2,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: p.lineStrong, width: 2),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.file(
                          File(widget.framePath ?? widget.webpPath),
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => Center(
                            child: Text('الصورة مش ظاهرة',
                                style: TextStyle(color: p.muted, fontSize: 13)),
                          ),
                        ),
                      ),
                      if (widget.opusPath != null)
                        const Positioned(
                          left: 8,
                          bottom: 8,
                          child: SoundBadge(size: 18, key: Key('result-sound-badge')),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  Text('${(widget.durationMs / 1000).toStringAsFixed(1)} ثانية · 512 في 512',
                      style: TextStyle(color: p.muted, fontSize: 13)),
                  if (widget.note.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 24),
                      padding: const EdgeInsets.all(12),
                      decoration:
                          BoxDecoration(color: T.beige, borderRadius: BorderRadius.circular(12)),
                      child: Text(widget.note,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: T.ink, fontSize: 13, height: 1.4)),
                    ),
                  ],
                  const SizedBox(height: 6),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
            child: Column(
              children: [
                if (widget.opusPath != null) ...[
                  SoftButton(_playing ? 'بيتشغّل…' : 'اسمع الصوت',
                      icon: Icons.volume_up, dark: true, onTap: _playing ? null : _play),
                  const SizedBox(height: 8),
                ],
                RedButton('إضافة لواتساب', icon: Icons.chat, onTap: widget.onAddToWhatsApp),
                const SizedBox(height: 8),
                SoftButton('حفظ في حزمة تانية', icon: Icons.create_new_folder, dark: true, onTap: widget.onNewPack),
                const SizedBox(height: 8),
                SoftButton('رجوع للتعديل', icon: Icons.arrow_back, dark: true, onTap: widget.onBackToEdit),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

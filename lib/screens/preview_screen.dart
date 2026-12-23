import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../theme.dart';
import 'save_sheet.dart';

/// معاينة الستيكر بعد إنشائه — لازم تبقى تحت Scaffold/Material عشان متطلعش سودا.
class PreviewScreen extends StatefulWidget {
  const PreviewScreen({
    super.key,
    required this.webpPath,
    required this.framePath,
    required this.opusPath,
    required this.durationMs,
    required this.note,
  });

  final String webpPath;

  /// أول إطار من الستيكر الناتج — بيتعرض بدل أي معاينة محسوبة.
  final String? framePath;
  final String? opusPath;
  final int durationMs;
  final String note;

  @override
  State<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends State<PreviewScreen> {
  final _player = AudioPlayer();
  bool _playing = false;

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _play() async {
    final p = widget.opusPath;
    if (p == null) return;
    setState(() => _playing = true);
    await _player.stop();
    await _player.play(DeviceFileSource(p));
    await _player.onPlayerComplete.first;
    if (mounted) setState(() => _playing = false);
  }

  @override
  Widget build(BuildContext context) {
    final size = (MediaQuery.of(context).size.width - 64).clamp(120.0, 320.0);
    return Scaffold(
      backgroundColor: T.ink,
      appBar: AppBar(backgroundColor: T.ink, elevation: 0, title: const Text('معاينة الستيكر')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        color: T.ink2,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: T.red, width: 2),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.file(
                        File(widget.framePath ?? widget.webpPath),
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Center(
                          child: Text('الصورة مش ظاهرة', style: T.onDarkSmall),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text('${(widget.durationMs / 1000).toStringAsFixed(1)} ثانية · ٥١٢×٥١٢',
                        style: T.onDarkSmall),
                    if (widget.note.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 24),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: T.beige,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(widget.note,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: T.ink, fontSize: 13, height: 1.4)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                children: [
                  if (widget.opusPath != null) ...[
                    SoftButton(_playing ? 'بيتشغّل…' : 'اسمع الصوت',
                        icon: Icons.volume_up, dark: true, onTap: _playing ? null : _play),
                    const SizedBox(height: 10),
                  ],
                  RedButton('حفظ في حزمة', onTap: () {
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => SaveSheet(
                        webpPath: widget.webpPath,
                        opusPath: widget.opusPath,
                        durationMs: widget.durationMs,
                      ),
                    ));
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

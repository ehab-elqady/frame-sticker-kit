import 'dart:io';

import 'package:flutter/material.dart';

import '../error_log.dart';
import '../ffmpeg_tools.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';

/// شاشة الحفظ — Scaffold كامل (مش Container عايم) عشان متطلعش سودا.
class SaveSheet extends StatefulWidget {
  const SaveSheet({super.key, required this.webpPath, required this.opusPath, required this.durationMs});
  final String webpPath;
  final String? opusPath;
  final int durationMs;

  @override
  State<SaveSheet> createState() => _SaveSheetState();
}

class _SaveSheetState extends State<SaveSheet> {
  Pack? _target;
  final _name = TextEditingController(text: 'حزمة جديدة');
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final pack = _target ??
          await Store.i.createPack(_name.text.trim().isEmpty ? 'حزمة' : _name.text.trim());
      final dir = Store.i.packDir(pack);
      final sid = Store.i.newStickerId();
      final webp = File('${dir.path}/$sid.webp');
      File(widget.webpPath).copySync(webp.path);
      String? opusName;
      if (widget.opusPath != null) {
        final src = File(widget.opusPath!);
        if (src.existsSync()) {
          src.copySync('${dir.path}/$sid.opus');
          opusName = '$sid.opus';
        }
      }
      pack.stickers.add(Sticker(
        id: sid,
        webp: '$sid.webp',
        opus: opusName,
        durationMs: widget.durationMs,
      ));
      if (pack.stickers.length == 1) {
        // أيقونة الحزمة تحسين شكلي — لو فشلت مش هنفشل الحفظ.
        try {
          await FfmpegTools.trayIcon(webp.path, '${dir.path}/tray.webp');
        } catch (e, st) {
          ErrorLog.record(e, st, where: 'trayIcon');
        }
      }
      await Store.i.bumpVersion(pack);
      if (!mounted) return;
      setState(() => _busy = false);
      // بنرجع للرئيسية، وبعدها بنستخدم الـmessenger اللي اتقفل قبل القفل — مش الـcontext الميت.
      nav.popUntil((r) => r.isFirst);
      messenger.showSnackBar(
        SnackBar(content: Text('تمت الإضافة إلى «${pack.name}» · ${pack.count} ستيكر')),
      );
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'SaveSheet._save');
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text('الحفظ فشل: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final packs = Store.i.packs;
    return Scaffold(
      backgroundColor: T.beige,
      appBar: AppBar(
        backgroundColor: T.beige,
        foregroundColor: T.ink,
        elevation: 0,
        title: const Text('حفظ في حزمة', style: TextStyle(color: T.ink, fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const Text('كل حزمة لازم ٣ ستيكرات على الأقل عشان تتصدّر لواتساب.', style: T.small),
          const SizedBox(height: 14),
          ...packs.map((p) {
            final sel = _target?.id == p.id;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                onTap: () => setState(() => _target = sel ? null : p),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: sel ? T.red : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: sel ? T.red : T.beigeDeep, width: 2),
                  ),
                  child: Row(
                    children: [
                      Icon(sel ? Icons.check_circle : Icons.folder_outlined,
                          color: sel ? Colors.white : T.muted, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(p.name,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: sel ? Colors.white : T.ink)),
                      ),
                      Text('${p.count} ستيكر',
                          style: TextStyle(fontSize: 13, color: sel ? Colors.white70 : T.muted)),
                    ],
                  ),
                ),
              ),
            );
          }),
          if (_target == null) ...[
            const SizedBox(height: 6),
            TextField(
              controller: _name,
              style: T.body,
              decoration: InputDecoration(
                labelText: 'اسم الحزمة الجديدة',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
          const SizedBox(height: 18),
          RedButton('حفظ', busy: _busy, onTap: _busy ? null : _save),
        ],
      ),
    );
  }
}

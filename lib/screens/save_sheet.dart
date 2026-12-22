import 'dart:io';

import 'package:flutter/material.dart';

import '../ffmpeg_tools.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';

class SaveSheet extends StatefulWidget {
  const SaveSheet({super.key, required this.webpPath, required this.opusPath, required this.durationMs});
  final String webpPath;
  final String opusPath;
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
    setState(() => _busy = true);
    final pack = _target ?? await Store.i.createPack(_name.text.trim().isEmpty ? 'حزمة' : _name.text.trim());
    final dir = Store.i.packDir(pack);
    final sid = Store.i.newStickerId();
    final webp = File('${dir.path}/$sid.webp');
    final opus = File('${dir.path}/$sid.opus');
    File(widget.webpPath).copySync(webp.path);
    File(widget.opusPath).copySync(opus.path);
    pack.stickers.add(Sticker(
      id: sid,
      webp: '$sid.webp',
      opus: '$sid.opus',
      durationMs: widget.durationMs,
    ));
    if (pack.stickers.length == 1) {
      await FfmpegTools.trayIcon(webp.path, '${dir.path}/tray.webp');
    }
    await Store.i.bumpVersion(pack);
    if (!mounted) return;
    setState(() => _busy = false);
    Navigator.of(context).popUntil((r) => r.isFirst);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تمت الإضافة إلى «${pack.name}» · ${pack.count} ستيكر')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final packs = Store.i.packs;
    return Container(
      decoration: const BoxDecoration(color: T.beige, borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetTitle('حفظ في حزمة', sub: 'كل حزمة لازم ٣ ستيكرات على الأقل عشان تتصدّر لواتساب.'),
          const SizedBox(height: 14),
          if (packs.isNotEmpty)
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: packs.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final p = packs[i];
                  final sel = _target?.id == p.id;
                  return GestureDetector(
                    onTap: () => setState(() => _target = sel ? null : p),
                    child: Container(
                      width: 150,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: sel ? T.red : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: sel ? T.red : T.beigeDeep, width: 2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: sel ? Colors.white : T.ink)),
                          const SizedBox(height: 4),
                          Text('${p.count} ستيكر',
                              style: TextStyle(fontSize: 13, color: sel ? Colors.white70 : T.muted)),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          if (_target == null) ...[
            const SizedBox(height: 12),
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
          const SizedBox(height: 14),
          RedButton('حفظ', busy: _busy, onTap: _busy ? null : _save),
        ],
      ),
    );
  }
}

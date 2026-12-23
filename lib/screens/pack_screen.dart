import 'dart:io';

import 'package:flutter/material.dart';

import '../ffmpeg_tools.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../wa.dart';

class PackScreen extends StatefulWidget {
  const PackScreen({super.key, required this.packId});
  final String packId;

  @override
  State<PackScreen> createState() => _PackScreenState();
}

class _PackScreenState extends State<PackScreen> {
  Pack? get pack => Store.i.byId(widget.packId);
  bool _busy = false;
  final Set<String> _selected = {};

  Future<void> _export() async {
    final p = pack!;
    if (!p.canExport) return;
    setState(() => _busy = true);
    final ok = await WhatsApp.addPack(id: p.id, name: p.name);
    final listed = await WhatsApp.isWhitelisted(p.id);
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok || listed
          ? 'التحديث بقى متاح لواتساب — افتح واتساب وشوف الحزمة.'
          : 'واتساب مردّش إن الحزمة اتضافت. جرّب تفتح واتساب وتضيفها من هناك.'),
    ));
  }

  Future<void> _rename() async {
    final p = pack!;
    final c = TextEditingController(text: p.name);
    final v = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: T.beige,
        title: const Text('اسم الحزمة', style: T.h1),
        content: TextField(controller: c, style: T.body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(context, c.text.trim()), child: const Text('حفظ')),
        ],
      ),
    );
    if (v != null && v.isNotEmpty) {
      setState(() => p.name = v);
      await Store.i.bumpVersion(p);
    }
  }

  Future<void> _deleteSticker(Sticker s) async {
    final p = pack!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: T.beige,
        title: const Text('حذف الستيكر؟', style: T.h1),
        content: Text(
          p.count - 1 < Wa.minStickers
              ? 'بعد الحذف هيفضل ${p.count - 1} ستيكر، والحزمة مش هتقدر تتصدّر لواتساب لحد ما تكمّل 3.'
              : 'الستيكر هيتشال من الحزمة، ونسخة واتساب القديمة هتفضل زي ما هي لحد ما تعمل تحديث.',
          style: T.body,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('احذف')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => p.stickers.remove(s));
    Store.i.stickerFile(p, s).deleteSync();
    Store.i.soundFile(p, s)?.deleteSync();
    await Store.i.bumpVersion(p);
  }

  Future<void> _deletePack() async {
    final p = pack!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: T.beige,
        title: const Text('حذف الحزمة؟', style: T.h1),
        content: const Text(
            'الحزمة هتتشال من التطبيق. لو كانت متضافة على واتساب، النسخة اللي هناك هتفضل موجودة.', style: T.body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('احذف')),
        ],
      ),
    );
    if (ok != true) return;
    await Store.i.deletePack(p);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _partialExport() async {
    final p = pack!;
    if (_selected.length < Wa.minStickers) return;
    final name = '${p.name} — ${_selected.length}';
    final np = await Store.i.createPack(name);
    final dir = Store.i.packDir(np);
    for (final s in p.stickers.where((s) => _selected.contains(s.id))) {
      final src = Store.i.stickerFile(p, s);
      final snd = Store.i.soundFile(p, s);
      if (src.existsSync()) src.copySync('${dir.path}/${s.webp}');
      if (snd != null && snd.existsSync()) snd.copySync('${dir.path}/${s.opus}');
      np.stickers.add(Sticker(id: s.id, webp: s.webp, opus: s.opus, emojis: List<String>.from(s.emojis), durationMs: s.durationMs));
    }
    final tray = File('${Store.i.packDir(p).path}/tray.webp');
    if (tray.existsSync()) tray.copySync('${dir.path}/tray.webp');
    await Store.i.touch(np);
    if (!mounted) return;
    setState(() => _selected.clear());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('اتعملت حزمة «${np.name}» — الأصلية زي ما هي.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = pack;
    if (p == null) return const Scaffold(body: Center(child: Text('الحزمة مش موجودة')));
    final selecting = _selected.isNotEmpty;
    final ordered = Store.i.stickersOrdered(p);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: T.ink,
        elevation: 0,
        title: Text(p.name),
        actions: [
          IconButton(onPressed: _rename, icon: const Icon(Icons.edit_outlined), tooltip: 'تعديل الاسم'),
          IconButton(onPressed: _deletePack, icon: const Icon(Icons.delete_outline), tooltip: 'حذف الحزمة'),
        ],
      ),
      body: Column(
        children: [
          if (!p.canExport)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: T.beige,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: T.red, width: 2),
              ),
              child: Text(
                'الحزمة ناقصة: فيها ${p.count} من ${Wa.minStickers}. التصدير لواتساب هيفتح لما تكمّل 3.',
                style: const TextStyle(color: T.ink, fontWeight: FontWeight.w700),
              ),
            ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3, mainAxisSpacing: 12, crossAxisSpacing: 12),
              itemCount: ordered.length,
              itemBuilder: (_, i) {
                final s = ordered[i];
                final f = Store.i.stickerFile(p, s);
                final sel = _selected.contains(s.id);
                return GestureDetector(
                  onTap: selecting
                      ? () => setState(() => sel ? _selected.remove(s.id) : _selected.add(s.id))
                      : () => _pickEmojis(p, s),
                  onLongPress: () => _deleteSticker(s),
                  child: Container(
                    decoration: BoxDecoration(
                      color: T.ink2,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: sel ? T.red : Colors.transparent, width: 3),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (f.existsSync())
                          Image.file(f, fit: BoxFit.cover)
                        else
                          const Icon(Icons.broken_image_outlined, color: T.beigeDeep),
                        Align(
                          alignment: Alignment.topRight,
                          child: IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: s.pinned ? 'شيل التثبيت' : 'ثبّت الملصق في الأول',
                            icon: Icon(
                              s.pinned ? Icons.push_pin : Icons.push_pin_outlined,
                              size: 18,
                              color: s.pinned ? T.red : Colors.white70,
                            ),
                            onPressed: () async {
                              await Store.i.setStickerPinned(p, s, !s.pinned);
                              if (mounted) setState(() {});
                            },
                          ),
                        ),
                        if (sel)
                          const Align(
                            alignment: Alignment.topLeft,
                            child: Padding(
                              padding: EdgeInsets.all(6),
                              child: Icon(Icons.check_circle, color: T.red, size: 22),
                            ),
                          )
                        else
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              key: Key('emoji-chip-${s.id}'),
                              margin: const EdgeInsets.all(6),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: T.ink.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(s.emojis.take(3).join(' '),
                                  style: const TextStyle(fontSize: 13, color: Colors.white)),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            color: T.ink,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selecting) ...[
                  SoftButton('تصدير ${_selected.length} كحزمة جديدة', icon: Icons.call_split,
                      dark: true, onTap: _selected.length >= Wa.minStickers ? _partialExport : null),
                  const SizedBox(height: 10),
                  SoftButton('إلغاء الاختيار', dark: true, onTap: () => setState(() => _selected.clear())),
                ] else ...[
                  SoftButton('تصدير جزء من الحزمة', icon: Icons.checklist, dark: true,
                      onTap: () => setState(() => _selected.add(p.stickers.first.id))),
                  const SizedBox(height: 10),
                  RedButton(p.canExport ? 'إضافة لواتساب' : 'ناقصة — محتاج 3 ستيكرات',
                      busy: _busy, onTap: p.canExport && !_busy ? _export : null),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static const _emojiChoices = [
    '😀','😂','😍','🥰','😎','😭','😡','🤔','👍','👏','🙏','🔥',
    '❤️','💔','🎉','✨','😴','🤯','😅','🙈','🐱','🐶','⚽','🎵',
    '☕','🍕','💯','👌','🤝','🥳'
  ];

  /// شيب صغير: لحد ٣ إيموجي للستيكر، بتتحفظ وتتصدّر لواتساب.
  Future<void> _pickEmojis(Pack pack, Sticker sticker) async {
    final picked = List<String>.from(sticker.emojis);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: T.beige,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('إيموجي الستيكر (لحد ٣)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: T.ink)),
            const SizedBox(height: 4),
            Text('واتساب بيستخدمها عشان يلاقي الستيكر في البحث.',
                style: TextStyle(fontSize: 13, color: T.muted)),
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final e in _emojiChoices)
                GestureDetector(
                  onTap: () => setSheet(() {
                    if (picked.contains(e)) {
                      picked.remove(e);
                    } else if (picked.length < 3) {
                      picked.add(e);
                    }
                  }),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: picked.contains(e) ? T.red : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: T.beigeDeep),
                    ),
                    child: Text(e, style: const TextStyle(fontSize: 20)),
                  ),
                ),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('إلغاء'),
                ),
              ),
              Expanded(
                child: FilledButton(
                  onPressed: () {
                    sticker.emojis = picked.isEmpty ? const ['😀'] : picked.take(3).toList();
                    Store.i.save();
                    Navigator.of(ctx).pop();
                    setState(() {});
                  },
                  child: const Text('حفظ'),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

}

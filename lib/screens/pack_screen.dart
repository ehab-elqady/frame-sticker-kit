import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../ads.dart';
import '../error_log.dart';
import '../ffmpeg_tools.dart';
import '../models.dart';
import '../pack_share.dart';
import '../store.dart';
import '../sticker_filter.dart';
import '../widgets/sticker_preview.dart';
import '../theme.dart';
import '../wa.dart';
import 'sticker_text_screen.dart';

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
  // بند ٧: فلتر بالوصف/الإيموجي + تحديد الكل.
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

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
        backgroundColor: Pal.of(context).surface,
        title: Text('اسم الحزمة',
            style: TextStyle(
                fontSize: 22, fontWeight: FontWeight.w800, color: Pal.of(context).text)),
        content: TextField(
            controller: c,
            style: TextStyle(color: Pal.of(context).text, fontSize: 15)),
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
        backgroundColor: Pal.of(context).surface,
        title: Text('حذف الستيكر؟',
            style: TextStyle(
                fontSize: 22, fontWeight: FontWeight.w800, color: Pal.of(context).text)),
        content: Text(
          p.count - 1 < Wa.minStickers
              ? 'بعد الحذف هيفضل ${p.count - 1} ستيكر، والحزمة مش هتقدر تتصدّر لواتساب لحد ما تكمّل 3.'
              : 'الستيكر هيتشال من الحزمة، ونسخة واتساب القديمة هتفضل زي ما هي لحد ما تعمل تحديث.',
          style: TextStyle(
              color: Pal.of(context).text, fontSize: 15, height: 1.45),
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
        backgroundColor: Pal.of(context).surface,
        title: Text('حذف الحزمة؟',
            style: TextStyle(
                fontSize: 22, fontWeight: FontWeight.w800, color: Pal.of(context).text)),
        content: Text(
            'الحزمة هتتشال من التطبيق. لو كانت متضافة على واتساب، النسخة اللي هناك هتفضل موجودة.',
            style: TextStyle(
                color: Pal.of(context).text, fontSize: 15, height: 1.45)),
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

  /// نقل الملصقات المحددة لمجموعة موجودة أو جديدة (بند ٢).
  Future<void> _moveSelected() async {
    final src = pack!;
    final ids = List<String>.from(_selected);
    if (ids.isEmpty) return;
    final others = Store.i.packs.where((x) => x.id != src.id).toList();
    final choice = await showDialog<Object>(
      context: context,
      builder: (_) => SimpleDialog(
        title: Text('نقل ${ids.length} ملصق إلى', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        children: [
          for (final o in others)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, o),
              child: Text('${o.name} (${o.count})'),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'new'),
            child: const Text('حزمة جديدة…'),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    Pack target;
    if (choice == 'new') {
      final c = TextEditingController(text: 'حزمة جديدة');
      final name = await showDialog<String>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('اسم الحزمة الجديدة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          content: TextField(controller: c),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            TextButton(onPressed: () => Navigator.pop(context, c.text.trim()), child: const Text('إنشاء')),
          ],
        ),
      );
      if (name == null) return;
      target = await Store.i.createPack(name.isEmpty ? 'حزمة' : name);
      if (!mounted) return;
    } else {
      target = choice as Pack;
    }
    final dir = Store.i.packDir(target);
    var moved = 0;
    for (final id in ids) {
      final s = src.stickers.firstWhere((x) => x.id == id, orElse: () => Sticker(id: id, webp: ''));
      if (s.webp.isEmpty) continue;
      final file = Store.i.stickerFile(src, s);
      final snd = Store.i.soundFile(src, s);
      if (file.existsSync()) file.copySync('${dir.path}/${s.webp}');
      if (snd != null && snd.existsSync()) snd.copySync('${dir.path}/${s.opus}');
      target.stickers.add(Sticker(
        id: s.id,
        webp: s.webp,
        opus: s.opus,
        emojis: List<String>.from(s.emojis),
        durationMs: s.durationMs,
        pinned: s.pinned,
        description: s.description,
        rights: s.rights,
      ));
      src.stickers.removeWhere((x) => x.id == id);
      file.deleteSync();
      snd?.deleteSync();
      moved++;
    }
    await Store.i.bumpVersion(src);
    await Store.i.bumpVersion(target);
    if (!mounted) return;
    setState(() => _selected.clear());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('اتنقل $moved ملصق إلى «${target.name}».')),
    );
  }

  /// حذف جماعي بتأكيد بيعرض العدد (بند ٢).
  Future<void> _deleteSelected() async {
    final p = pack!;
    final ids = List<String>.from(_selected);
    if (ids.isEmpty) return;
    final left = p.count - ids.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('حذف ${ids.length} ملصق؟', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        content: Text(left < Wa.minStickers
            ? 'هيفضل $left ستيكر، والحزمة مش هتقدر تتصدّر لواتساب لحد ما تكمّل ${Wa.minStickers}.'
            : 'الملصقات هتتشال من الحزمة. نسخة واتساب القديمة هتفضل زي ما هي لحد ما تعمل تحديث.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('احذف')),
        ],
      ),
    );
    if (ok != true) return;
    for (final id in ids) {
      final s = p.stickers.firstWhere((x) => x.id == id, orElse: () => Sticker(id: id, webp: ''));
      if (s.webp.isEmpty) continue;
      Store.i.stickerFile(p, s).deleteSync();
      Store.i.soundFile(p, s)?.deleteSync();
      p.stickers.removeWhere((x) => x.id == id);
    }
    await Store.i.bumpVersion(p);
    if (!mounted) return;
    setState(() => _selected.clear());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('اتحذف ${ids.length} ملصق.')),
    );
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
      np.stickers.add(Sticker(
        id: s.id,
        webp: s.webp,
        opus: s.opus,
        emojis: List<String>.from(s.emojis),
        durationMs: s.durationMs,
        pinned: s.pinned,
        description: s.description,
        rights: s.rights,
      ));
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
    final shown = filterStickers(ordered, _query);
    return Scaffold(
      appBar: AppBar(
        // من الثيم: الشريط كان أسود محفور فيطلع أسود في الوضع الفاتح.
        backgroundColor: Pal.of(context).surface,
        foregroundColor: Pal.of(context).text,
        elevation: 0,
        title: Text(p.name, style: TextStyle(color: Pal.of(context).text)),
        actions: [
          IconButton(onPressed: _rename, icon: const Icon(Icons.edit), tooltip: 'تعديل الاسم'),
          IconButton(onPressed: _deletePack, icon: const Icon(Icons.delete), tooltip: 'حذف الحزمة'),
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
                color: Pal.of(context).surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Pal.of(context).accent, width: 2),
              ),
              child: Text(
                'الحزمة ناقصة: فيها ${p.count} من ${Wa.minStickers}. التصدير لواتساب هيفتح لما تكمّل 3.',
                style: TextStyle(
                    color: Pal.of(context).text, fontWeight: FontWeight.w700),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              key: const Key('pack-filter'),
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'فلتر بالوصف أو الإيموجي',
                prefixIcon: const FaIcon(FontAwesomeIcons.magnifyingGlass, size: 18),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        key: const Key('pack-filter-clear'),
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(() {
                          _search.clear();
                          _query = '';
                        }),
                      ),
                isDense: true,
              ),
            ),
          ),
          if (_query.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text('${shown.length} من ${ordered.length}',
                    key: const Key('filter-count'),
                    style: TextStyle(fontSize: 12, color: Pal.of(context).muted)),
              ),
            ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3, mainAxisSpacing: 12, crossAxisSpacing: 12),
              itemCount: shown.length,
              itemBuilder: (_, i) {
                final s = shown[i];
                final f = Store.i.stickerFile(p, s);
                final sel = _selected.contains(s.id);
                return GestureDetector(
                  key: Key('sticker-card-${s.id}'),
                  onTap: selecting
                      ? () => setState(() => sel ? _selected.remove(s.id) : _selected.add(s.id))
                      : () => showStickerPreview(
                            context,
                            webpPath: f.path,
                            opusPath: Store.i.soundFile(p, s)?.path,
                            title: p.name,
                          ),
                  onLongPress: () => _deleteSticker(s),
                  child: Container(
                    decoration: BoxDecoration(
                      // من الثيم: في الفاتح فاتح وفي الغامق غامق.
                      color: Pal.of(context).surface2,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: sel ? Pal.of(context).mark : Colors.transparent, width: 3),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (f.existsSync())
                          Image.file(f, fit: BoxFit.cover)
                        else
                          Icon(Icons.broken_image, color: Pal.of(context).muted),
                        if (s.opus != null)
                          const Positioned(left: 6, bottom: 6, child: SoundBadge(size: 14)),
                        // الإيموجي بقى ليه زرار لوحده، لأن الضغطة على الكارت
                        // بقت بتفتح المعاينة.
                        if (!selecting)
                          Positioned(
                            left: 2,
                            top: 2,
                            child: IconButton(
                              key: Key('emoji-btn-${s.id}'),
                              onPressed: () => _pickEmojis(p, s),
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.emoji_emotions, size: 18),
                              color: Pal.of(context).muted,
                              tooltip: 'الإيموجي',
                            ),
                          ),
                        Align(
                          alignment: Alignment.topRight,
                          child: IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: s.pinned ? 'شيل التثبيت' : 'ثبّت الملصق في الأول',
                            icon: Icon(
                              s.pinned ? Icons.push_pin : Icons.push_pin,
                              size: 18,
                              color: s.pinned ? Pal.of(context).accent : Pal.of(context).muted,
                            ),
                            onPressed: () async {
                              await Store.i.setStickerPinned(p, s, !s.pinned);
                              if (mounted) setState(() {});
                            },
                          ),
                        ),
                        if (sel)
                          Align(
                            alignment: Alignment.topLeft,
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              // دايرة مليانة: علامة التحديد لازم تبان فوق أي صورة،
                              // مش لون أيقونة سايح فوق الصورة.
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                    color: Pal.of(context).mark, shape: BoxShape.circle),
                                child: Icon(Icons.check,
                                    color: Pal.of(context).onMark, size: 16),
                              ),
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
                                color: const Color(0xCC111214),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(s.emojis.take(3).join(' '),
                                  style: const TextStyle(fontSize: 13, color: Color(0xFFFFFFFF))),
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
            color: Pal.of(context).surface,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selecting) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text('${_selected.length} محددين',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: Pal.of(context).text)),
                  ),
                  SoftButton('تصدير ${_selected.length} كحزمة جديدة', icon: Icons.call_split,
                      dark: Pal.of(context).dark, onTap: _selected.length >= Wa.minStickers ? _partialExport : null),
                  const SizedBox(height: 10),
                  SoftButton('نقل لمجموعة تانية', icon: Icons.drive_file_move,
                      dark: Pal.of(context).dark, onTap: _moveSelected),
                  const SizedBox(height: 10),
                  SoftButton('حذف المحددين (${_selected.length})', icon: Icons.delete,
                      dark: Pal.of(context).dark, onTap: _deleteSelected),
                  const SizedBox(height: 10),
                  if (shown.length != _selected.length)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SoftButton('تحديد الكل (${shown.length})', icon: Icons.done_all,
                          dark: Pal.of(context).dark,
                          onTap: () => setState(() => _selected.addAll(shown.map((e) => e.id)))),
                    ),
                  SoftButton('إلغاء الاختيار', dark: Pal.of(context).dark, onTap: () => setState(() => _selected.clear())),
                ] else ...[
                  SoftButton('تحديد الكل (${shown.length})', icon: Icons.checklist, dark: Pal.of(context).dark,
                      onTap: shown.isEmpty
                          ? null
                          : () => setState(() => _selected.addAll(shown.map((e) => e.id)))),
                  const SizedBox(height: 10),
                  RedButton(p.canExport ? 'إضافة لواتساب' : 'ناقصة — محتاج 3 ستيكرات',
                      busy: _busy, onTap: p.canExport && !_busy ? _export : null),
                  const SizedBox(height: 10),
                  SoftButton('مشاركة الحزمة (بلوتوث / واي فاي)', icon: Icons.ios_share,
                      dark: Pal.of(context).dark, onTap: _busy ? null : () => _sharePack(p)),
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

  /// مشاركة الحزمة كملف واحد في شير شيت أندرويد — إعلان واحد للعملية.
  Future<void> _sharePack(Pack pack) async {
    final gate = await Ads.gate.run('مشاركة حزمة');
    if (!gate.allowed) {
      _toast(gate.reason);
      return;
    }
    setState(() => _busy = true);
    String msg;
    try {
      final path = await PackShare.share(pack);
      msg = path == null ? 'مقدرتش أجهّز الملف.' : 'الحزمة جاهزة للمشاركة.';
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'PackScreen._sharePack');
      msg = 'المشاركة فشلت: $e';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    _toast(msg);
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// كتابة نص على ستيكر موجود: بيفتح شاشة النص، والحفظ بيطلّع نسخة جديدة.
  Future<void> _addText(Pack pack, Sticker s) async {
    final gate = await Ads.gate.run('كتابة نص على ستيكر');
    if (!gate.allowed) {
      _toast(gate.reason);
      return;
    }
    if (!mounted) return;
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => StickerTextScreen(packId: pack.id, stickerId: s.id)));
    if (!mounted) return;
    if (ok == true) {
      setState(() {});
      _toast('اتعملت نسخة بالنص — الأصل زي ما هو.');
    }
  }

  /// نسخة من الستيكر بدون صوت — إعلان واحد للعملية.
  Future<void> _copyWithoutSound(Pack pack, Sticker s) async {
    final gate = await Ads.gate.run('تعديل ستيكر');
    if (!gate.allowed) {
      _toast(gate.reason);
      return;
    }
    final copy = await Store.i.copyStickerWithoutSound(pack, s);
    if (!mounted) return;
    setState(() {});
    _toast(copy == null
        ? 'ملف الستيكر مش موجود على الجهاز'
        : 'اتعملت نسخة بدون صوت في نفس الحزمة.');
  }

  /// تغيير صوت الستيكر من ملف على الجهاز — إعلان واحد للعملية.
  Future<void> _changeSound(Pack pack, Sticker s) async {
    final gate = await Ads.gate.run('تعديل ستيكر');
    if (!gate.allowed) {
      _toast(gate.reason);
      return;
    }
    if (FfmpegTools.disabled) {
      _toast('تغيير الصوت مش متاح على الويب');
      return;
    }
    final picked = await FilePicker.pickFile(type: FileType.audio);
    final path = picked?.path;
    if (path == null || !mounted) return;
    setState(() => _busy = true);
    final tmp = await getTemporaryDirectory();
    final out = '${tmp.path}/snd_${s.id}.opus';
    final ms = s.durationMs > 0 ? s.durationMs : 3000;
    final converted = await FfmpegTools.buildSound(
      input: path,
      startMs: 0,
      durationMs: ms,
      outPath: out,
    );
    String msg;
    if (converted == null) {
      msg = 'الصوت ماقدرتش أحوّله (أو أكبر من ٢٥٦ ك.ب). الستيكر زي ما هو.';
    } else {
      final ok = await Store.i.setStickerSound(pack, s, converted);
      msg = ok ? 'اتغير صوت الستيكر.' : 'ملف الصوت مش موجود. الستيكر زي ما هو.';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    _toast(msg);
  }

  /// بلوك نص صغير جوه شيب الستيكر: عنوان + النص المحفوظ مع الستيكر.
  Widget _infoBlock(BuildContext ctx, String title, String value) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Pal.of(ctx).surface2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Pal.of(ctx).line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Pal.of(ctx).muted)),
            const SizedBox(height: 2),
            Text(value,
                key: Key('sticker-info-${title == 'الوصف' ? 'description' : 'rights'}'),
                style: TextStyle(
                    fontSize: 13, height: 1.4, color: Pal.of(ctx).text)),
          ],
        ),
      );

  /// شيب صغير: لحد ٣ إيموجي للستيكر، بتتحفظ وتتصدّر لواتساب.
  Future<void> _pickEmojis(Pack pack, Sticker sticker) async {
    final picked = List<String>.from(sticker.emojis);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Pal.of(context).surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('إيموجي الستيكر (لحد ٣)',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Pal.of(ctx).text)),
            const SizedBox(height: 4),
            Text('واتساب بيستخدمها عشان يلاقي الستيكر في البحث.',
                style: TextStyle(fontSize: 13, color: Pal.of(ctx).muted)),
            if (sticker.description.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              _infoBlock(ctx, 'الوصف', sticker.description),
            ],
            if (sticker.rights.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              _infoBlock(ctx, 'الحقوق', sticker.rights),
            ],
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
                      color: picked.contains(e)
                          ? Pal.of(ctx).mark
                          : Pal.of(ctx).surface2,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Pal.of(ctx).line),
                    ),
                    child: Text(e, style: const TextStyle(fontSize: 20)),
                  ),
                ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              if (sticker.opus != null)
                Expanded(
                  child: TextButton.icon(
                    key: const Key('sticker-no-sound'),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _copyWithoutSound(pack, sticker);
                    },
                    icon: const Icon(Icons.volume_off, size: 18),
                    label: const Text('نسخة بدون صوت'),
                  ),
                ),
              Expanded(
                child: TextButton.icon(
                  key: const Key('sticker-change-sound'),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _changeSound(pack, sticker);
                  },
                  icon: const Icon(Icons.music_note, size: 18),
                  label: const Text('تغيير الصوت'),
                ),
              ),
            ]),
            const SizedBox(height: 2),
            TextButton.icon(
              key: const Key('sticker-add-text'),
              onPressed: () {
                Navigator.of(ctx).pop();
                _addText(pack, sticker);
              },
              icon: const Icon(Icons.text_fields, size: 18),
              label: const Text('كتابة نص على الستيكر'),
            ),
            const SizedBox(height: 6),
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

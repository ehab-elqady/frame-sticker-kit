import 'package:flutter/material.dart';

import '../share_intent.dart';
import '../models.dart';
import '../store.dart';
import '../wa.dart';
import '../theme.dart';
import 'pack_screen.dart';
import 'editor_screen.dart';
import '../ads.dart';
import '../pack_export.dart';
import 'download_log_screen.dart';
import 'import_screen.dart';
import 'logs_screen.dart';
import '../i18n.dart';
import 'settings_screen.dart';
import 'pick_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  void _refresh() => setState(() {});

  /// تحديد أكتر من حزمة للتصدير مرة واحدة (إعلان واحد للمجموعة).
  final Set<String> _selected = {};
  bool _exporting = false;

  bool get _selecting => _selected.isNotEmpty;

  void _toggle(String id) => setState(() {
        if (_selected.contains(id)) {
          _selected.remove(id);
        } else {
          _selected.add(id);
        }
      });

  Future<void> _exportSelected() async {
    final packs = Store.i.packsOrdered.where((p) => _selected.contains(p.id)).toList();
    if (packs.isEmpty) return;
    final gate = await Ads.gate.run('تصدير حزم');
    if (!mounted) return;
    if (!gate.allowed) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(gate.reason)));
      return;
    }
    setState(() => _exporting = true);
    final out = await PackExport.exportMany(
      packs,
      (p) => WhatsApp.addPack(id: p.id, name: p.name),
    );
    if (!mounted) return;
    setState(() {
      _exporting = false;
      _selected.clear();
    });
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(out.allOk ? 'تم التصدير' : 'التصدير خلص — مش كله'),
        content: Text(out.message),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('تمام')),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    ShareIntent.latest.addListener(_onShared);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onShared());
  }

  @override
  void dispose() {
    ShareIntent.latest.removeListener(_onShared);
    super.dispose();
  }

  /// مشاركة واردة: رابط ⇒ شاشة التحميل تبدأ لوحدها، ملف فيديو ⇒ المحرر على طول.
  Future<void> _onShared() async {
    final data = ShareIntent.latest.value;
    if (data == null || !mounted) return;
    ShareIntent.latest.value = null;
    final type = data['type'] ?? '';
    // حزمة لقطة واردة: بنقراها ونعرضها للمستخدم قبل ما تتضاف.
    if (type == 'pack' && (data['path'] ?? '').isNotEmpty) {
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ImportScreen(
                path: data['path']!,
                onImported: (pack) {
                  Navigator.of(context).pop();
                  _refresh();
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('اتضافت حزمة «${pack.name}» — ${pack.count} ستيكر.')));
                },
              )));
      _refresh();
      return;
    }
    if (type == 'video' && (data['path'] ?? '').isNotEmpty) {
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => EditorScreen(videoPath: data['path']!)));
      _refresh();
      return;
    }
    final url = ShareIntent.firstUrl(data['text'] ?? '');
    if (url == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('مفيش رابط فيديو في اللي شاركته')));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => PickScreen(initialLink: url, autoStart: true)));
    _refresh();
  }

  Future<void> _newSticker() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PickScreen()));
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final packs = Store.i.packsOrdered;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.bg,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: tr('settings'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
          IconButton(
            tooltip: 'سجل التحميلات',
            key: const Key('open-download-log'),
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const DownloadLogScreen())),
          ),
          IconButton(
            tooltip: 'آخر الأخطاء',
            icon: const Icon(Icons.bug_report_outlined),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const LogsScreen())),
          ),
        ],
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('لقطة',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: p.text)),
            Text('ستيكر متحرك بصوت من فيديو',
                style: TextStyle(fontSize: 13, color: p.muted)),
          ],
        ),
      ),
      body: packs.isEmpty
          ? _empty()
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
              itemCount: packs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) => _PackTile(
                pack: packs[i],
                onChanged: _refresh,
                selecting: _selecting,
                selected: _selected.contains(packs[i].id),
                onLongPress: () => _toggle(packs[i].id),
                onTapSelect: () => _toggle(packs[i].id),
              ),
            ),
      bottomSheet: Container(
        color: p.bg,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        child: _selecting
            ? Column(mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Text('${_selected.length} حزم محددين',
                      key: const Key('packs-selected-count'),
                      style: TextStyle(
                          color: p.text, fontWeight: FontWeight.w800)),
                  const Spacer(),
                  TextButton(
                    onPressed: () => setState(_selected.clear),
                    child: Text('إلغاء', style: TextStyle(color: p.muted)),
                  ),
                ]),
                RedButton(
                  _exporting ? 'بيصدّر…' : 'تصدير لواتساب (${_selected.length})',
                  icon: Icons.send,
                  onTap: _exporting ? null : _exportSelected,
                ),
              ])
            : RedButton('ستيكر جديد', icon: Icons.add, onTap: _newSticker),
      ),
    );
  }

  Widget _empty() {
    final p = Pal.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 96,
              width: 96,
              decoration: BoxDecoration(
                color: T.red.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(color: T.red, width: 2),
              ),
              child: const Icon(Icons.movie_filter_outlined, color: T.red, size: 44),
            ),
            const SizedBox(height: 20),
            Text('لسه مفيش حزم',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.text)),
            const SizedBox(height: 8),
            Text(
              'اختار فيديو من جهازك، اقصّ 10 ثواني، واعمل ستيكر بصوت يشتغل جوه واتساب.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, height: 1.45, color: p.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _PackTile extends StatelessWidget {
  const _PackTile({
    required this.pack,
    required this.onChanged,
    this.selecting = false,
    this.selected = false,
    this.onLongPress,
    this.onTapSelect,
  });
  final Pack pack;
  final VoidCallback onChanged;
  final bool selecting;
  final bool selected;
  final VoidCallback? onLongPress;
  final VoidCallback? onTapSelect;

  @override
  Widget build(BuildContext context) {
    final cover = pack.stickers.isEmpty ? null : Store.i.stickerFile(pack, pack.stickers.first);
    final p = Pal.of(context);
    return Material(
      color: selected ? p.pill : p.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onLongPress: onLongPress,
        onTap: () async {
          if (selecting) {
            onTapSelect?.call();
            return;
          }
          await Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => PackScreen(packId: pack.id)));
          onChanged();
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 64,
                  width: 64,
                  child: cover != null && cover.existsSync()
                      ? Image.file(cover, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _ph(context))
                      : _ph(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pack.name,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.text),
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text('${pack.count} ستيكر · إصدار ${pack.imageDataVersion}',
                        style: TextStyle(fontSize: 13, color: p.muted)),
                  ],
                ),
              ),
              IconButton(
                tooltip: pack.pinned ? 'شيل التثبيت' : 'ثبّت الحزمة في الأول',
                icon: Icon(pack.pinned ? Icons.push_pin : Icons.push_pin_outlined,
                    color: pack.pinned ? p.text : p.muted, size: 22),
                onPressed: () async {
                  await Store.i.setPackPinned(pack, !pack.pinned);
                  onChanged();
                },
              ),
              Icon(pack.canExport ? Icons.check_circle : Icons.error_outline,
                  color: pack.canExport ? p.text : p.accent, size: 22),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ph(BuildContext context) {
    final p = Pal.of(context);
    return Container(color: p.surface2, child: Icon(Icons.image_outlined, color: p.muted));
  }
}

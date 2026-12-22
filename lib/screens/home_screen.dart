import 'package:flutter/material.dart';

import '../main.dart';
import '../share_intent.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'pack_screen.dart';
import 'editor_screen.dart';
import 'logs_screen.dart';
import 'pick_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  void _refresh() => setState(() {});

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
    final packs = Store.i.packs;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: T.ink,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'آخر الأخطاء',
            icon: const Icon(Icons.bug_report_outlined),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const LogsScreen())),
          ),
        ],
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('لقطة', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
            Text('ستيكر متحرك بصوت من فيديو · $appVersion', style: T.onDarkSmall),
          ],
        ),
      ),
      body: packs.isEmpty
          ? _empty()
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
              itemCount: packs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) => _PackTile(pack: packs[i], onChanged: _refresh),
            ),
      bottomSheet: Container(
        color: T.ink,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        child: RedButton('ستيكر جديد', icon: Icons.add, onTap: _newSticker),
      ),
    );
  }

  Widget _empty() {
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
            const Text('لسه مفيش حزم', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: T.beige)),
            const SizedBox(height: 8),
            const Text(
              'اختار فيديو من جهازك، اقصّ ١٠ ثواني، واعمل ستيكر بصوت يشتغل جوه واتساب.',
              textAlign: TextAlign.center,
              style: T.onDarkSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _PackTile extends StatelessWidget {
  const _PackTile({required this.pack, required this.onChanged});
  final Pack pack;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final cover = pack.stickers.isEmpty ? null : Store.i.stickerFile(pack, pack.stickers.first);
    return Material(
      color: T.ink2,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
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
                      ? Image.file(cover, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _ph())
                      : _ph(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pack.name,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: T.beige),
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text('${pack.count} ستيكر · إصدار ${pack.imageDataVersion}', style: T.onDarkSmall),
                  ],
                ),
              ),
              Icon(pack.canExport ? Icons.check_circle : Icons.error_outline,
                  color: pack.canExport ? T.beige : T.red, size: 22),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ph() => Container(color: T.beigeDeep, child: const Icon(Icons.image_outlined, color: T.muted));
}

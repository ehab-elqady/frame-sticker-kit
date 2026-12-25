import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../download_log.dart';
import 'editor_screen.dart';
import 'pick_screen.dart';
import '../media_cache.dart';
import '../theme.dart';

/// سجل التحميلات: كل محاولة بحالتها وسببها، بفلتر وحذف. الشاشة نفسها مجانية بلا إعلان.
class DownloadLogScreen extends StatefulWidget {
  const DownloadLogScreen({super.key});

  @override
  State<DownloadLogScreen> createState() => _DownloadLogScreenState();
}

class _DownloadLogScreenState extends State<DownloadLogScreen> {
  DownloadStatus? _filter;
  final Set<String> _selected = {};

  bool get _selecting => _selected.isNotEmpty;

  String _when(int ms) {
    if (ms == 0) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}  ${two(d.hour)}:${two(d.minute)}';
  }

  String _took(DownloadEntry e) {
    if (e.endedAt == null) return '';
    final s = ((e.endedAt! - e.startedAt) / 1000).round();
    return s < 60 ? '$sث' : '${(s / 60).toStringAsFixed(1)}د';
  }

  /// ألوان الحالة من دلالتها: مكتمل أخضر · فاشل أحمر · متوقف رمادي مقروء.
  Color _statusColor(Pal p, DownloadStatus s) => switch (s) {
        DownloadStatus.complete => p.ok,
        DownloadStatus.failed => p.error,
        DownloadStatus.stopped => p.muted,
        DownloadStatus.running => p.pill,
      };

  Future<void> _confirmDelete() async {
    final n = _selected.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('حذف $n من السجل؟'),
        content: const Text('ده بيمسح السطور من السجل بس — الملفات نفسها مش بتتأثر.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.of(c).pop(true), child: Text('حذف ($n)')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      DownloadLog.i.deleteIds(_selected);
      _selected.clear();
    });
  }

  String _mb(int bytes) => '${(bytes / 1048576).toStringAsFixed(1)} م.ب';

  /// بند ١ من ٢٣/١٢: حذف كل السجل.
  Future<void> _confirmDeleteAll() async {
    final n = DownloadLog.i.entries.length;
    if (n == 0) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('حذف $n من السجل؟'),
        content: const Text('ده بيمسح سجل المحاولات بس — الملفات والستيكرات مش بتتأثر.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.of(c).pop(true), child: Text('حذف ($n)')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    DownloadLog.i.deleteIds(DownloadLog.i.entries.map((e) => e.id).toList());
    setState(() {});
  }

  Future<void> _confirmClearCache() async {
    final n = MediaCache.i.listing().length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('امسح الكاش؟'),
        content: Text(
            'فيه $n ملف في الكاش (${_mb(MediaCache.i.sizeBytes)}). لو مسحتهم، الفيديوهات هتتنزّل تاني لما تفتح روابطها.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('امسح')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final removed = MediaCache.i.clear();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('اتمسح $removed ملف من الكاش.')));
  }

  /// إعادة تحميل نفس الرابط من غير ما المستخدم يكتبه تاني.
  Future<void> _reload(String link) async {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => PickScreen(initialLink: link, autoStart: true)));
  }

  Future<void> _copyLink(String link) async {
    await Clipboard.setData(ClipboardData(text: link));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('الرابط اتنسخ.')));
  }

  /// مسار الملف للسطر: المسار المسجّل لو موجود، وإلا الكاش بمفتاح الرابط.
  String? _fileFor(DownloadEntry e) {
    if (e.path.isNotEmpty && File(e.path).existsSync()) return e.path;
    return MediaCache.i.lookup(e.source)?.path;
  }

  Future<void> _openInEditor(String link, {String? known}) async {
    final f = (known != null && File(known).existsSync())
        ? File(known)
        : MediaCache.i.lookup(link);
    if (f == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('الملف مش في الكاش — افتح الرابط من شاشة الإنشاء.')));
      return;
    }
    final isVideo = !RegExp(r'\.(jpg|jpeg|png|webp)$', caseSensitive: false).hasMatch(f.path);
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => isVideo
            ? EditorScreen(videoPath: f.path)
            : EditorScreen(imagePath: f.path)));
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final rows = DownloadLog.i.filtered(_filter);
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        foregroundColor: p.text,
        elevation: 0,
        title: Text('سجل التحميلات',
            style: TextStyle(color: p.text, fontWeight: FontWeight.w800)),
        actions: [
          if (_selecting)
            IconButton(
              key: const Key('log-delete-selected'),
              tooltip: 'حذف المحدد',
              icon: Icon(Icons.delete, color: p.error),
              onPressed: _confirmDelete,
            )
          else
            IconButton(
              key: const Key('clear-cache'),
            tooltip: 'امسح الكاش (${_mb(MediaCache.i.sizeBytes)})',
            icon: Icon(Icons.cleaning_services, color: p.text),
            onPressed: _confirmClearCache,
          ),
          if (!_selecting && DownloadLog.i.entries.isNotEmpty)
            IconButton(
              key: const Key('log-delete-all'),
              tooltip: 'حذف الكل',
              icon: Icon(Icons.delete_sweep, color: p.error),
              onPressed: _confirmDeleteAll,
            ),
          if (!_selecting && DownloadLog.i.entries.isNotEmpty)
            IconButton(
              key: const Key('log-select-all'),
              tooltip: 'تحديد الكل',
              icon: Icon(Icons.checklist, color: p.text),
              onPressed: () => setState(() =>
                  _selected.addAll(rows.map((e) => e.id))),
            ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Row(children: [
              _chip(p, 'الكل (${DownloadLog.i.entries.length})', null),
              const SizedBox(width: 8),
              _chip(p, 'مكتمل (${DownloadLog.i.countOf(DownloadStatus.complete)})',
                  DownloadStatus.complete),
              const SizedBox(width: 8),
              _chip(p, 'فاشل (${DownloadLog.i.countOf(DownloadStatus.failed)})',
                  DownloadStatus.failed),
              const SizedBox(width: 8),
              _chip(p, 'متوقف (${DownloadLog.i.countOf(DownloadStatus.stopped)})',
                  DownloadStatus.stopped),
            ]),
          ),
          if (_selecting)
            Container(
              key: const Key('log-action-bar'),
              color: p.surface2,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(children: [
                Text('${_selected.length} محددين',
                    style: TextStyle(color: p.text, fontWeight: FontWeight.w800)),
                const Spacer(),
                TextButton(
                  onPressed: () => setState(_selected.clear),
                  child: Text('إلغاء التحديد', style: TextStyle(color: p.muted)),
                ),
              ]),
            ),
          Expanded(
            child: rows.isEmpty
                ? Center(
                    child: Text('مفيش محاولات تحميل لسه',
                        key: const Key('log-empty'), style: TextStyle(color: p.muted)),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                    itemCount: rows.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final e = rows[i];
                      final sel = _selected.contains(e.id);
                      final c = _statusColor(p, e.status);
                      return InkWell(
                        key: Key('log-row-${e.id}'),
                        onTap: () => setState(() {
                          if (sel) {
                            _selected.remove(e.id);
                          } else {
                            _selected.add(e.id);
                          }
                        }),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: sel ? p.pill : p.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                                color: sel ? p.pill : p.lineStrong, width: 2),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: c.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: c.withValues(alpha: 0.6)),
                                  ),
                                  child: Text(downloadStatusLabel(e.status),
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: sel ? p.onPill : c)),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  // العزل بالـLRI/PDI: من غير كده «0ث» بتلزق في
                                  // التاريخ وتقراه مقلوب (02026-12-25 …).
                                  child: Text('\u2066${_when(e.startedAt)}\u2069',
                                      textDirection: TextDirection.ltr,
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: sel ? p.onPill : p.muted)),
                                ),
                                if (_took(e).isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsetsDirectional.only(start: 8),
                                    child: Text('\u2066${_took(e)}\u2069',
                                        textDirection: TextDirection.ltr,
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: sel ? p.onPill : p.muted)),
                                  ),
                              ]),
                              const SizedBox(height: 6),
                              Text(e.source,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(
                                      fontSize: 13,
                                      height: 1.35,
                                      color: sel ? p.onPill : p.text)),
                              if (!_selecting && e.status == DownloadStatus.complete)
                                Row(children: [
                                  Icon(
                                      _fileFor(e) == null ? Icons.cloud_off : Icons.offline_pin,
                                      size: 14,
                                      color: p.muted),
                                  const SizedBox(width: 4),
                                  Text(_fileFor(e) == null ? 'مش في الكاش' : 'جاهز من الكاش',
                                      key: Key('log-cache-${e.id}'),
                                      style: TextStyle(fontSize: 12, color: p.muted)),
                                  if (_fileFor(e) == null) ...[
                                    const SizedBox(width: 6),
                                    TextButton(
                                      key: Key('log-reload-${e.id}'),
                                      onPressed: () => _reload(e.source),
                                      style: TextButton.styleFrom(
                                          padding:
                                              const EdgeInsets.symmetric(horizontal: 8)),
                                      child: Text('إعادة تحميل',
                                          style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: p.text)),
                                    ),
                                  ],
                                ]),
                              if (!_selecting)
                                Row(children: [
                                  TextButton(
                                    key: Key('log-copy-${e.id}'),
                                    onPressed: () => _copyLink(e.source),
                                    style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 8)),
                                    child: Text('انسخ الرابط',
                                        style: TextStyle(fontSize: 12, color: p.muted)),
                                  ),
                                  if (MediaCache.i.lookup(e.source) != null)
                                    TextButton(
                                      key: Key('log-open-${e.id}'),
                                      onPressed: () =>
                                          _openInEditor(e.source, known: _fileFor(e)),
                                      style: TextButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 8)),
                                      child: Text('افتح في المحرر',
                                          style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: p.text)),
                                    ),
                                ]),
                              if (e.reason.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(e.reason,
                                    style: TextStyle(
                                        fontSize: 12,
                                        height: 1.35,
                                        color: sel ? p.onPill : p.muted)),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _chip(Pal p, String label, DownloadStatus? status) {
    final on = _filter == status;
    return InkWell(
      key: Key('log-filter-${status?.name ?? 'all'}'),
      onTap: () => setState(() {
        _filter = status;
        _selected.clear();
      }),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: on ? p.pill : p.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: on ? p.pill : p.lineStrong),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: on ? p.onPill : p.text)),
      ),
    );
  }
}

import 'dart:io';

import 'package:flutter/material.dart';

import '../error_log.dart';
import '../models.dart';
import '../pack_bundle.dart';
import '../store.dart';
import '../theme.dart';

/// حزمة واردة من حد تاني: بنقراها الأول ونقول للمستخدم إيه فيها، وبعد موافقته
/// بتتحول حزمة جديدة. أي حزمة مرفوضة بتظهر بسببها — مفيش استيراد صامت.
class ImportScreen extends StatefulWidget {
  const ImportScreen({super.key, required this.path, this.onImported});

  final String path;
  final void Function(Pack pack)? onImported;

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  BundleContents? _contents;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _read();
  }

  void _read() {
    try {
      _contents = PackBundle.read(widget.path);
    } on BundleError catch (e) {
      _error = e.reason;
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'ImportScreen.read');
      _error = 'الملف مش مقروء.';
    }
  }

  Future<void> _import() async {
    setState(() => _busy = true);
    try {
      final pack = await Store.i.importBundle(widget.path);
      if (!mounted) return;
      setState(() => _busy = false);
      widget.onImported?.call(pack);
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'ImportScreen.import');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e is BundleError ? e.reason : 'الاستيراد فشل: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final c = _contents;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        foregroundColor: p.text,
        elevation: 0,
        title: Text('حزمة واردة',
            style: TextStyle(color: p.text, fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          if (_error != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.error, width: 2),
              ),
              child: Text(_error!,
                  key: const Key('import-error'),
                  style: TextStyle(color: p.text, height: 1.45)),
            ),
            const SizedBox(height: 12),
            Text('مفيش حاجة اتضافت. الملف ده مش حزمة لقطة صالحة.',
                style: TextStyle(fontSize: 13, color: p.muted)),
          ] else if (c != null) ...[
            Text('حزمة «${c.pack.name}»',
                key: const Key('import-name'),
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w800, color: p.text)),
            const SizedBox(height: 6),
            Text('${c.pack.stickers.length} ستيكر · ${_sizeLabel()}',
                style: TextStyle(fontSize: 13, color: p.muted)),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.lineStrong),
              ),
              child: Text(
                'هتتضاف كحزمة جديدة عندك. لو عندك حزمة بنفس الاسم، الجديدة بتاخد اسم «${c.pack.name} (2)» — مفيش حزمة موجودة بتتغير.',
                style: TextStyle(fontSize: 13, height: 1.45, color: p.text),
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 56,
              child: FilledButton(
                key: const Key('import-confirm'),
                style: FilledButton.styleFrom(
                  backgroundColor: p.pill,
                  foregroundColor: p.onPill,
                ),
                onPressed: _busy ? null : _import,
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('استيراد الحزمة',
                        style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _sizeLabel() {
    try {
      final bytes = File(widget.path).lengthSync();
      return bytes < 1024 * 1024
          ? '${(bytes / 1024).round()} ك.ب'
          : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} م.ب';
    } catch (_) {
      return '';
    }
  }
}

import 'dart:io';

import 'package:flutter/material.dart';

import '../ads.dart';
import '../app_info.dart';
import '../error_log.dart';
import '../ffmpeg_tools.dart';
import '../models.dart';
import '../rewarded_gate.dart';
import '../store.dart';
import '../theme.dart';

/// جسم الحفظ — بيتعرض جوه نفس Scaffold المحرر. مفيش Scaffold ولا Navigator هنا خالص.
class SaveSheet extends StatefulWidget {
  const SaveSheet({
    super.key,
    required this.webpPath,
    required this.opusPath,
    required this.durationMs,
    required this.onSaved,
    required this.onCancel,
    this.sameSourcePack,
    this.sameSourceStickerId,
  });
  final String webpPath;
  final String? opusPath;
  final int durationMs;
  final void Function(Pack pack) onSaved;
  final VoidCallback onCancel;

  /// بند ٦: لو الحزمة دي فيها ستيكر محفوظ من نفس المقطع في الجلسة دي،
  /// بنسأل: نسخة جديدة ولا نكتب على القديم؟ (افتراضي: نسخة جديدة).
  final Pack? sameSourcePack;
  final String? sameSourceStickerId;

  @override
  State<SaveSheet> createState() => _SaveSheetState();
}

class _SaveSheetState extends State<SaveSheet> {
  Pack? _target;
  final _name = TextEditingController(text: 'حزمة جديدة');
  bool _busy = false;
  bool _overwrite = false;
  String _err = '';
  String _note = '';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    // إعلان مكافئ واحد لكل عملية حفظ.
    final gate = await Ads.gate.run('حفظ ستيكر');
    if (!gate.allowed) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _err = gate.reason;
      });
      return;
    }
    if (gate.outcome == AdGateOutcome.noAd && mounted) {
      setState(() => _note = gate.reason);
    }
    try {
      final pack = _target ??
          await Store.i.createPack(_name.text.trim().isEmpty ? 'حزمة' : _name.text.trim());
      if (_overwrite && widget.sameSourceStickerId != null) {
        Sticker? old;
        for (final st in pack.stickers) {
          if (st.id == widget.sameSourceStickerId) old = st;
        }
        if (old != null) {
          final ok = await Store.i.replaceStickerFiles(pack, old,
              webpPath: widget.webpPath,
              opusPath: widget.opusPath,
              durationMs: widget.durationMs);
          if (!mounted) return;
          setState(() => _busy = false);
          if (ok) {
            widget.onSaved(pack);
          } else {
            setState(() => _err = 'ملف الستيكر مش موجود.');
          }
          return;
        }
      }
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
        // الوصف والحقوق بيتحفظوا مع الستيكر الجديد وقت إنشائه.
        description: AppInfo.i.description.trim(),
        rights: AppInfo.i.rightsWithApp,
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
      widget.onSaved(pack); // مفيش تنقّل — الأب هو اللي بيغيّر الحالة
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'SaveSheet._save');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _err = 'الحفظ فشل: $e';
      });
    }
  }

  bool get _showOverwriteChoice =>
      widget.sameSourceStickerId != null &&
      widget.sameSourcePack != null &&
      _target?.id == widget.sameSourcePack!.id;

  Widget _pickChip({
    required Key key,
    required Pal pal,
    required bool on,
    required String label,
    required VoidCallback onTap,
  }) =>
      SizedBox(
        height: 36,
        child: OutlinedButton(
          key: key,
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            side: BorderSide(color: on ? pal.accent : pal.lineStrong, width: on ? 1 : 1.5),
            backgroundColor: on ? pal.pill : null,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                  color: on ? pal.accentOnPill : pal.text)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final packs = Store.i.packs;
    final pal = Pal.of(context);
    return Container(
      key: const Key('save-view'),
      color: pal.bg,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(children: [
            IconButton(
              onPressed: _busy ? null : widget.onCancel,
              icon: Icon(Icons.arrow_back, color: pal.text),
              tooltip: 'رجوع',
            ),
            const SizedBox(width: 4),
            Text('حفظ في حزمة',
                style: TextStyle(color: pal.text, fontWeight: FontWeight.w800, fontSize: 18)),
          ]),
          Text('كل حزمة لازم 3 ستيكرات على الأقل عشان تتصدّر لواتساب.',
              style: TextStyle(fontSize: 13, height: 1.4, color: pal.muted)),
          if (_showOverwriteChoice) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('overwrite-choice'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: pal.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: pal.lineStrong),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      'الحزمة دي فيها ستيكر محفوظ من نفس المقطع. تكتب على القديم ولا تحفظ نسخة جديدة؟',
                      style: TextStyle(fontSize: 13, height: 1.4, color: pal.text)),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: _pickChip(
                        key: const Key('pick-new-copy'),
                        pal: pal,
                        on: !_overwrite,
                        label: 'نسخة جديدة',
                        onTap: () => setState(() => _overwrite = false),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _pickChip(
                        key: const Key('pick-overwrite'),
                        pal: pal,
                        on: _overwrite,
                        label: 'أكتب على القديم',
                        onTap: () => setState(() => _overwrite = true),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
          ],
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
                    color: sel ? pal.pill : pal.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: sel ? pal.pill : pal.lineStrong, width: 2),
                  ),
                  child: Row(
                    children: [
                      Icon(sel ? Icons.check_circle : Icons.folder_outlined,
                          color: sel ? pal.onPill : pal.muted, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(p.name,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: sel ? pal.onPill : pal.text)),
                      ),
                      Text('${p.count} ستيكر',
                          style: TextStyle(fontSize: 13, color: sel ? pal.onPill : pal.muted)),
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
              style: TextStyle(fontSize: 15, height: 1.45, color: pal.text),
              decoration: InputDecoration(
                labelText: 'اسم الحزمة الجديدة',
                labelStyle: TextStyle(color: pal.muted),
                filled: true,
                fillColor: pal.surface,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: pal.lineStrong),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: pal.pill, width: 2),
                ),
              ),
            ),
          ],
          if (_err.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(_err, style: TextStyle(color: pal.error, fontSize: 13)),
          ],
          if (_note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(_note, style: TextStyle(color: pal.muted, fontSize: 12)),
          ],
          const SizedBox(height: 18),
          PillPrimary('حفظ', busy: _busy, onTap: _busy ? null : _save),
        ],
      ),
    );
  }
}

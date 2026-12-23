import 'dart:io';

import 'package:flutter/material.dart';

import '../theme.dart';

/// شريط زمني بمصغّرات حقيقية من الفيديو + مقبضين للسحب + مؤشر تشغيل.
/// سحب المقبض هو الطريقة الأساسية لتحديد المقطع، والمدة بتتحسب لوحدها.
class TrimBar extends StatefulWidget {
  const TrimBar({
    super.key,
    required this.thumbs,
    required this.total,
    required this.start,
    required this.end,
    required this.position,
    required this.maxDuration,
    required this.onChanged,
    this.onSeek,
  });

  final List<File> thumbs;
  final Duration total;
  final Duration start;
  final Duration end;
  final Duration position;
  final Duration maxDuration;
  final void Function(Duration start, Duration end) onChanged;

  /// تنقل: ضغطة على الشريط بتحرّك المؤشر للحظة دي (زي برامج المونتاج).
  final void Function(Duration position)? onSeek;

  @override
  State<TrimBar> createState() => _TrimBarState();
}

class _TrimBarState extends State<TrimBar> {
  static const _minGap = 300; // 0.3 ث أقل مدة
  int? _dragging; // 0 = بداية، 1 = نهاية
  double? _downX;

  double _xFor(Duration d, double w) {
    final t = widget.total.inMilliseconds;
    if (t <= 0) return 0;
    return (d.inMilliseconds / t).clamp(0.0, 1.0) * w;
  }

  Duration _snap(Duration d) {
    final ms = (d.inMilliseconds / 100).round() * 100; // دقة ٠.١ ثانية
    return Duration(milliseconds: ms);
  }

  void _dragTo(double dx, double w) {
    final t = widget.total.inMilliseconds;
    if (t <= 0) return;
    final ms = ((dx / w).clamp(0.0, 1.0) * t).round();
    var start = widget.start.inMilliseconds;
    var end = widget.end.inMilliseconds;
    final which = _dragging ?? ((ms - start).abs() <= (ms - end).abs() ? 0 : 1);
    final maxMs = widget.maxDuration.inMilliseconds;

    if (which == 0) {
      start = ms;
      if (start > end - _minGap) start = end - _minGap;
      if (start < 0) start = 0;
      if (end - start > maxMs) end = start + maxMs;
    } else {
      end = ms;
      if (end < start + _minGap) end = start + _minGap;
      if (end > t) end = t;
      if (end - start > maxMs) start = end - maxMs;
    }
    if (start < 0) start = 0;
    if (end > t) end = t;
    widget.onChanged(_snap(Duration(milliseconds: start)), _snap(Duration(milliseconds: end)));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (ctx, box) {
      final w = box.maxWidth;
      final h = box.maxHeight;
      final sx = _xFor(widget.start, w);
      final ex = _xFor(widget.end, w);
      final px = _xFor(widget.position, w);
      return Listener(
        onPointerDown: (e) => _downX = e.localPosition.dx,
        child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (d) {
          final dx = _downX ?? d.localPosition.dx;
          _dragging = (dx - sx).abs() <= (dx - ex).abs() ? 0 : 1;
          _dragTo(dx, w);
        },
        onHorizontalDragUpdate: (d) => _dragTo(d.localPosition.dx, w),
        onHorizontalDragEnd: (_) => _dragging = null,
        child: Stack(
          children: [
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: Row(
                  children: [
                    for (final f in widget.thumbs)
                      Expanded(
                        child: Image.file(
                          f,
                          fit: BoxFit.cover,
                          height: h,
                          errorBuilder: (_, __, ___) =>
                              Container(color: T.ink2, height: h),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            // بره المقطع بيبقى معتّم
            Positioned(left: 0, top: 0, bottom: 0, width: sx.clamp(0, w), child: _shade()),
            Positioned(left: ex.clamp(0, w), top: 0, bottom: 0, right: 0, child: _shade()),
            // الإطار المختار
            Positioned(
              left: sx.clamp(0, w),
              width: (ex - sx).clamp(0, w),
              top: 0,
              bottom: 0,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: T.red, width: 2.5),
                ),
              ),
            ),
            // مقبض البداية
            Positioned(
              left: (sx - 7).clamp(0, w - 14),
              top: 0,
              bottom: 0,
              child: _handle(),
            ),
            // مقبض النهاية
            Positioned(
              left: (ex - 7).clamp(0, w - 14),
              top: 0,
              bottom: 0,
              child: _handle(),
            ),
            // مؤشر التشغيل
            Positioned(
              left: (px - 1).clamp(0, w - 2),
              top: 0,
              bottom: 0,
              child: Container(width: 2, color: Colors.white),
            ),
          ],
        ),
      ),
      );
    });
  }

  Widget _shade() => Container(color: Colors.black.withValues(alpha: 0.62));

  Widget _handle() => Container(
        width: 14,
        decoration: BoxDecoration(
          color: T.red,
          borderRadius: BorderRadius.circular(4),
        ),
        child: const Center(
          child: SizedBox(
            width: 2,
            height: 18,
            child: DecoratedBox(decoration: BoxDecoration(color: Colors.white70)),
          ),
        ),
      );
}

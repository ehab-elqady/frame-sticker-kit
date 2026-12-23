import 'package:flutter/material.dart';

import '../text_overlay.dart';

/// طبقة النصوص فوق الفيديو في مربع القص — نفس الحجم النسبي اللي هيتحفظ في الستيكر.
class StickerTextLayer extends StatelessWidget {
  const StickerTextLayer({
    super.key,
    required this.texts,
    required this.side,
    this.paintText = true,
    required this.selected,
    required this.onTap,
    required this.onScaleStart,
    required this.onScaleUpdate,
    this.accent = const Color(0xFFFF3B30),
  });

  final List<StickerText> texts;

  /// لو false: النص مش بيترسم هنا (بيتعرض من طبقة PNG) — بس اللمس والإطار.
  final bool paintText;

  /// طول ضلع مربع الستيكر على الشاشة بالبكسل.
  final double side;
  final int selected;
  final void Function(int index) onTap;
  final void Function(int index) onScaleStart;
  final void Function(int index, ScaleUpdateDetails details) onScaleUpdate;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final out = <Widget>[];
    for (var i = 0; i < texts.length; i++) {
      final t = texts[i];
      if (t.text.trim().isEmpty) continue;
      final fs = (t.size * side).clamp(4.0, side);
      final base = TextStyle(fontSize: fs, fontWeight: FontWeight.w900, height: 1.1);
      out.add(Positioned(
        left: t.pos.dx * side,
        top: t.pos.dy * side,
        child: FractionalTranslation(
          translation: const Offset(-0.5, -0.5),
          child: GestureDetector(
            key: Key('stage-text-$i'),
            behavior: HitTestBehavior.opaque,
            onTap: () => onTap(i),
            onScaleStart: (_) => onScaleStart(i),
            onScaleUpdate: (d) => onScaleUpdate(i, d),
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: selected == i
                  ? BoxDecoration(
                      border: Border.all(color: accent, width: 1),
                      borderRadius: BorderRadius.circular(4))
                  : null,
              child: paintText
                  ? Stack(children: [
                if (t.outline)
                  Text(
                    t.text,
                    style: base.copyWith(
                      foreground: Paint()
                        ..style = PaintingStyle.stroke
                        ..strokeWidth = (fs / 7).clamp(1.0, 8.0)
                        ..color = const Color(0xFF000000),
                    ),
                  ),
                Text(t.text, style: base.copyWith(color: t.color)),
              ])
                  : const SizedBox(width: 28, height: 28),
            ),
          ),
        ),
      ));
    }
    return Stack(clipBehavior: Clip.none, children: out);
  }
}

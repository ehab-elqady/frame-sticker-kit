import 'package:flutter/material.dart';

import '../fixed_text.dart';
import '../text_overlay.dart';
import '../text_png.dart';
import '../widgets/text_panel.dart';
import '../theme.dart';

/// شاشة النص الثابت: النص + الحجم + اللون + ٩ مواضع + معاينة حية.
/// المعاينة بترسم بنفس دالة الرسم اللي بتعمل صورة النص للستيكر (TextOverlay.paint).
class FixedTextScreen extends StatefulWidget {
  const FixedTextScreen({super.key});

  @override
  State<FixedTextScreen> createState() => _FixedTextScreenState();
}

class _FixedTextScreenState extends State<FixedTextScreen> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: FixedText.i.text);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final fx = FixedText.i;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        foregroundColor: p.text,
        elevation: 0,
        title: Text('النص الثابت',
            style: TextStyle(color: p.text, fontWeight: FontWeight.w800)),
      ),
      body: AnimatedBuilder(
        animation: fx,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Text('بيتحط تلقائي على كل ستيكر جديد. الستيكرات القديمة مش بتتغير.',
                style: TextStyle(fontSize: 13, height: 1.45, color: p.muted)),
            const SizedBox(height: 12),
            SwitchListTile(
              key: const Key('fx-enabled'),
              contentPadding: EdgeInsets.zero,
              value: fx.enabled,
              onChanged: (v) => fx.setEnabled(v),
              title: Text('مفعّل',
                  style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
            ),
            TextField(
              key: const Key('fx-text'),
              controller: _ctrl,
              onChanged: (v) => fx.setText(v),
              style: TextStyle(fontSize: 16, color: p.text),
              decoration: InputDecoration(
                labelText: 'النص',
                labelStyle: TextStyle(color: p.muted),
                filled: true,
                fillColor: p.surface,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: p.lineStrong),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: p.pill, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(children: [
              Text('الحجم', style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('${(fx.size * 100).round()}٪',
                  style: TextStyle(color: p.muted, fontSize: 13)),
            ]),
            Slider(
              key: const Key('fx-size'),
              value: fx.size,
              min: FixedText.minSize,
              max: FixedText.maxSize,
              activeColor: p.pill,
              onChanged: (v) => fx.setSize(v),
            ),
            const SizedBox(height: 6),
            Text('اللون', style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in TextPanel.palette)
                  InkWell(
                    key: Key('fx-color-${c.toARGB32().toRadixString(16)}'),
                    onTap: () => fx.setColor(c),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: c.toARGB32() == fx.colorValue ? p.text : p.lineStrong,
                          width: c.toARGB32() == fx.colorValue ? 3 : 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text('المكان', style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            _posGrid(p, fx),
            const SizedBox(height: 18),
            Text('معاينة', style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Center(child: _preview(p, fx)),
            const SizedBox(height: 8),
            Text('المعاينة بنفس دالة الرسم اللي بتعمل النص في الستيكر — اللي شايفه هو اللي بيتحفظ.',
                style: TextStyle(fontSize: 12, height: 1.4, color: p.muted)),
          ],
        ),
      ),
    );
  }

  Widget _posGrid(Pal p, FixedText fx) {
    return SizedBox(
      width: 168,
      height: 168,
      child: Stack(
        children: [
          for (var i = 0; i < 9; i++)
            Positioned(
              left: (i % 3) * 56.0,
              top: (i ~/ 3) * 56.0,
              child: InkWell(
                key: Key('fx-pos-$i'),
                onTap: () => fx.setPosIndex(i),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: i == fx.posIndex ? p.pill : p.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: i == fx.posIndex ? p.pill : p.lineStrong, width: 2),
                  ),
                  child: Icon(Icons.circle,
                      size: 8,
                      color: i == fx.posIndex ? p.onPill : p.muted),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _preview(Pal p, FixedText fx) {
    final t = fx.toStickerText();
    return Container(
      key: const Key('fx-preview'),
      width: 220,
      height: 220,
      decoration: BoxDecoration(
        color: p.surface2,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.lineStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: t == null
          ? Center(
              child: Text('النص مش شغّال',
                  style: TextStyle(color: p.muted, fontSize: 13)),
            )
          : CustomPaint(
              painter: _FxPainter(t),
              size: const Size(220, 220),
            ),
    );
  }
}

class _FxPainter extends CustomPainter {
  _FxPainter(this.text);
  final StickerText text;

  @override
  void paint(Canvas canvas, Size size) => TextOverlay.paint(canvas, size, [text]);

  @override
  bool shouldRepaint(_FxPainter old) =>
      old.text.text != text.text ||
      old.text.color != text.color ||
      old.text.size != text.size ||
      old.text.pos != text.pos;
}

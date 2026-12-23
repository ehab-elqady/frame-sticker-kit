import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/ffmpeg_tools.dart';
import 'package:laqta/text_overlay.dart';
import 'package:laqta/theme.dart';
import 'package:laqta/widgets/text_layer.dart';
import 'package:laqta/widgets/text_panel.dart';

/// لوحة النص: إضافة لحد ٣، لون، حجم، حدود، مسح — والطبقة اللي فوق الفيديو.
void main() {
  late List<StickerText> texts;
  late int sel;
  late TextEditingController ctrl;

  Future<void> pumpPanel(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: T.theme(),
      home: Scaffold(
        backgroundColor: T.beige,
        body: SingleChildScrollView(
          child: StatefulBuilder(
            builder: (ctx, setState) => TextPanel(
              texts: texts,
              selected: sel,
              controller: ctrl,
              onAdd: () => setState(() {
                texts.add(StickerText(text: 'نص ${texts.length + 1}'));
                sel = texts.length - 1;
              }),
              onSelect: (i) => setState(() => sel = i),
              onUpdate: (t) => setState(() => texts[sel] = t),
              onRemove: (i) => setState(() {
                texts.removeAt(i);
                sel = texts.isEmpty ? -1 : texts.length - 1;
              }),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
  }

  setUp(() {
    texts = [];
    sel = -1;
    ctrl = TextEditingController();
  });

  testWidgets('إضافة نص لحد ٣ وبعدها الزرار بيختفي', (tester) async {
    await pumpPanel(tester);
    expect(find.byKey(const Key('add-text')), findsOneWidget);
    await tester.tap(find.byKey(const Key('add-text')));
    await tester.pump();
    expect(texts.length, 1);
    expect(find.byKey(const Key('text-chip-0')), findsOneWidget);
    await tester.tap(find.byKey(const Key('add-text')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-text')));
    await tester.pump();
    expect(texts.length, 3);
    expect(find.byKey(const Key('add-text')), findsNothing);
    expect(find.text('3/3'), findsOneWidget);
  });

  testWidgets('اللون بيتغيّر من الباليت', (tester) async {
    texts = [const StickerText(text: 'أهلاً')];
    sel = 0;
    await pumpPanel(tester);
    await tester.tap(find.byKey(const Key('color-3')));
    await tester.pump();
    expect(texts[0].color, TextPanel.palette[3]);
  });

  testWidgets('الحجم بيتغيّر من السلايدر', (tester) async {
    texts = [const StickerText(text: 'أهلاً', size: 0.16)];
    sel = 0;
    await pumpPanel(tester);
    await tester.drag(find.byKey(const Key('text-size')), const Offset(60, 0));
    await tester.pump();
    expect(texts[0].size, greaterThan(0.16));
  });

  testWidgets('الحدود السودا بتتقفل وتتفتح', (tester) async {
    texts = [const StickerText(text: 'أهلاً', outline: true)];
    sel = 0;
    await pumpPanel(tester);
    await tester.tap(find.byKey(const Key('text-outline')));
    await tester.pump();
    expect(texts[0].outline, isFalse);
  });

  testWidgets('المسح بيشيل النص', (tester) async {
    texts = [const StickerText(text: 'واحد'), const StickerText(text: 'اتنين')];
    sel = 0;
    await pumpPanel(tester);
    await tester.tap(find.byKey(const Key('text-delete')));
    await tester.pump();
    expect(texts.length, 1);
    expect(texts[0].text, 'اتنين');
  });

  testWidgets('الكتابة في الخانة بتغيّر النص', (tester) async {
    texts = [const StickerText(text: 'قديم')];
    sel = 0;
    ctrl.text = 'قديم';
    await pumpPanel(tester);
    await tester.enterText(find.byKey(const Key('text-field')), 'جديد');
    await tester.pump();
    expect(texts[0].text, 'جديد');
  });

  testWidgets('الطبقة بترسم النص فوق الفيديو وبتبلّغ عن السحب والقرصة', (tester) async {
    final items = [
      const StickerText(text: 'فوق', pos: Offset(0.5, 0.3)),
      const StickerText(text: 'تحت', pos: Offset(0.5, 0.7)),
    ];
    double lastScale = 1;
    Offset lastDelta = Offset.zero;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 200,
            height: 200,
            child: StickerTextLayer(
              texts: items,
              side: 200,
              selected: 0,
              onTap: (_) {},
              onScaleStart: (_) {},
              onScaleUpdate: (i, d) {
                lastScale = d.scale;
                lastDelta = d.focalPointDelta;
              },
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    expect(find.byKey(const Key('stage-text-0')), findsOneWidget);
    expect(find.byKey(const Key('stage-text-1')), findsOneWidget);
    expect(find.text('فوق'), findsWidgets);

    final c = tester.getCenter(find.byKey(const Key('stage-text-0')));
    final g1 = await tester.startGesture(c - const Offset(8, 0));
    final g2 = await tester.startGesture(c + const Offset(8, 0));
    await g1.moveBy(const Offset(-20, 0));
    await g2.moveBy(const Offset(20, 0));
    await tester.pump();
    expect(lastScale, greaterThan(1.0));
    expect(lastDelta, isNotNull);
    await g1.up();
    await g2.up();
  });

  test('السحب والقرصة: الموضع والحجم بيتحسبوا نسبة من مربع الستيكر', () {
    const t = StickerText(text: 'x', size: 0.2, pos: Offset(0.5, 0.5));
    final moved = t.withGesture(
      basePos: const Offset(0.5, 0.5),
      baseSize: 0.2,
      scale: 2.0,
      accum: const Offset(50, -25),
      side: 100,
    );
    expect(moved.size, closeTo(0.4, 1e-9));
    expect(moved.pos.dx, closeTo(1.0, 1e-9)); // 0.5 + 50/100 وبيتقص عند 1
    expect(moved.pos.dy, closeTo(0.25, 1e-9));
    // مبيطلعش بره المربع ولا يتصغّر لصفر
    final tiny = t.withGesture(
      basePos: const Offset(0.5, 0.5),
      baseSize: 0.2,
      scale: 0.01,
      accum: const Offset(-900, 900),
      side: 100,
    );
    expect(tiny.size, greaterThanOrEqualTo(0.05));
    expect(tiny.pos.dx, 0.0);
    expect(tiny.pos.dy, 1.0);
  });

  test('فلاتر الستيكر فيها drawtext لكل نص، وبتتجاهل الفاضي وبتقص عند ٣', () {
    final chain = FfmpegTools.drawChain([
      const StickerText(text: 'أول'),
      const StickerText(text: '  '),
      const StickerText(text: 'تاني'),
    ], 512, '/tmp/f.ttf');
    expect('drawtext'.allMatches(chain).length, 2);
    expect(chain.contains('fontsize=72'), isTrue); // 0.14 * 512
    expect(chain.contains('fontfile='), isTrue);
    final four = FfmpegTools.drawChain([
      const StickerText(text: 'a'),
      const StickerText(text: 'b'),
      const StickerText(text: 'c'),
      const StickerText(text: 'd'),
    ], 512, null);
    expect('drawtext'.allMatches(four).length, 3);
    expect(FfmpegTools.drawChain(const [], 512, null), '');
  });
}

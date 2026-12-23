import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/fixed_text.dart';
import 'package:laqta/screens/editor_screen.dart';
import 'package:laqta/screens/fixed_text_screen.dart';
import 'package:laqta/text_overlay.dart';
import 'package:laqta/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FixedText.i.resetForTests();
  });

  test('مقفول أو فاضي = مفيش نص على الستيكر', () async {
    await FixedText.i.setText('لقطة');
    await FixedText.i.setEnabled(false);
    expect(FixedText.i.toStickerText(), isNull, reason: 'مقفول');

    await FixedText.i.setEnabled(true);
    await FixedText.i.setText('   ');
    expect(FixedText.i.toStickerText(), isNull, reason: 'مسافات بس');

    await FixedText.i.setText('لقطة');
    final t = FixedText.i.toStickerText();
    expect(t, isNotNull);
    expect(t!.text, 'لقطة');
    expect(t.pos, FixedText.positions[8]);
    expect(t.size, 0.12);
  });

  test('٩ مواضع مختلفة، والافتراضي تحت يمين', () async {
    expect(FixedText.positions.length, 9);
    expect(FixedText.positions.toSet().length, 9, reason: 'كل موضع مختلف');
    // الافتراضي ٨ = أسفل اليمين في العربية.
    expect(FixedText.i.posIndex, 8);
    expect(FixedText.i.pos.dy, greaterThan(0.5));
    expect(FixedText.i.pos.dx, greaterThan(0.5));
  });

  test('الحجم محصور في المدى', () async {
    await FixedText.i.setSize(0.9);
    expect(FixedText.i.size, FixedText.maxSize);
    await FixedText.i.setSize(0.001);
    expect(FixedText.i.size, FixedText.minSize);
  });

  test('الإعدادات بتتحفظ وبتترجع بعد إعادة التشغيل', () async {
    await FixedText.i.setEnabled(true);
    await FixedText.i.setText('من إيهاب');
    await FixedText.i.setSize(0.2);
    await FixedText.i.setPosIndex(3);
    await FixedText.i.setColor(const Color(0xFFFFFFFF));

    // نحاكي فتح التطبيق تاني: الذاكرة بتتصفّر (من غير كتابة) وبتتقرا من التخزين.
    FixedText.i.resetForTests();
    expect(FixedText.i.enabled, isFalse);
    await FixedText.i.load();
    expect(FixedText.i.enabled, isTrue);
    expect(FixedText.i.text, 'من إيهاب');
    expect(FixedText.i.size, 0.2);
    expect(FixedText.i.posIndex, 3);
    expect(FixedText.i.colorValue, 0xFFFFFFFF);
  });

  testWidgets('شاشة النص الثابت: كتابة وحجم وموضع ولون + معاينة حية', (tester) async {
    // شاشة عالية عشان كل عناصر الصفحة تتبني من غير سكرول.
    tester.view.physicalSize = const Size(1080, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const FixedTextScreen(),
    ));
    await tester.pumpAndSettle();

    expect(find.text('النص مش شغّال'), findsOneWidget);

    await tester.tap(find.byKey(const Key('fx-enabled')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('fx-text')), 'لقطة');
    await tester.pumpAndSettle();
    expect(FixedText.i.text, 'لقطة');
    expect(find.text('النص مش شغّال'), findsNothing, reason: 'المعاينة بقت شغالة');

    await tester.tap(find.byKey(const Key('fx-pos-0')));
    await tester.pumpAndSettle();
    expect(FixedText.i.posIndex, 0);
    expect(FixedText.i.pos, FixedText.positions[0]);

    await tester.drag(find.byKey(const Key('fx-size')), const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(FixedText.i.size, greaterThan(0.12));
  });

  testWidgets('المحرر الجديد بيبدأ بالنص الثابت، والمقفول مش بيحط حاجة', (tester) async {
    // مقفول: مفيش نص.
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: EditorScreen(
        imagePath: '/tmp/none.png',
        testSave: () async =>
            (webp: '/tmp/x.webp', frame: null, opus: null, ms: 0, note: ''),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.state<EditorScreenState>(find.byType(EditorScreen)).texts,
        isEmpty);

    // مفعّل وفيه نص: بيتحط تلقائي على الستيكر الجديد.
    await FixedText.i.setEnabled(true);
    await FixedText.i.setText('لقطة');
    await tester.pumpWidget(const SizedBox.shrink()); // نفك الشاشة القديمة
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: EditorScreen(
        imagePath: '/tmp/none.png',
        testSave: () async =>
            (webp: '/tmp/x.webp', frame: null, opus: null, ms: 0, note: ''),
      ),
    ));
    await tester.pumpAndSettle();
    final texts = tester.state<EditorScreenState>(find.byType(EditorScreen)).texts;
    expect(texts.length, 1);
    expect(texts.first.text, 'لقطة');
    expect(texts.first.pos, FixedText.i.pos);
    expect(texts.first.color, FixedText.i.color);
  });
}

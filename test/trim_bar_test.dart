import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/theme.dart';
import 'package:laqta/widgets/trim_bar.dart';

/// اختبار حقيقي للسحب: بنحرّك المقبض ونتأكد إن المقطع اتغيّر واتقص عند ١٠ ثواني.
void main() {
  const total = Duration(milliseconds: 30000);

  Future<({Duration start, Duration end})> dragEnd(
    WidgetTester tester, {
    required Duration start,
    required Duration end,
    required double dxFraction,
  }) async {
    var s = start, e = end;
    await tester.pumpWidget(MaterialApp(
      theme: T.theme(),
      home: Scaffold(
        backgroundColor: T.ink,
        body: Center(
          child: SizedBox(
            width: 300,
            height: 56,
            child: TrimBar(
              thumbs: const [],
              total: total,
              start: start,
              end: end,
              position: start,
              maxDuration: const Duration(milliseconds: 10000),
              onChanged: (a, b) {
                s = a;
                e = b;
              },
            ),
          ),
        ),
      ),
    ));
    await tester.pump();

    final box = tester.getRect(find.byType(TrimBar));
    final endX = box.left + box.width * (end.inMilliseconds / total.inMilliseconds);
    final g = await tester.startGesture(Offset(endX, box.center.dy));
    await g.moveBy(Offset(dxFraction * box.width, 0));
    await g.up();
    await tester.pump();
    return (start: s, end: e);
  }

  testWidgets('سحب مقبض النهاية بيقصّر المقطع', (tester) async {
    final r = await dragEnd(tester,
        start: const Duration(seconds: 2), end: const Duration(seconds: 8), dxFraction: -0.10);
    expect(r.end, lessThan(const Duration(seconds: 8)));
  });

  testWidgets('المقطع مبيعديش ١٠ ثواني مهما سحبت', (tester) async {
    final r = await dragEnd(tester,
        start: Duration.zero, end: const Duration(seconds: 5), dxFraction: 0.5);
    expect(r.end - r.start, lessThanOrEqualTo(const Duration(milliseconds: 10000)));
  });

  testWidgets('الدقة ٠.١ ثانية', (tester) async {
    final r = await dragEnd(tester,
        start: Duration.zero, end: const Duration(seconds: 9), dxFraction: -0.03);
    expect(r.end.inMilliseconds % 100, 0);
  });
}

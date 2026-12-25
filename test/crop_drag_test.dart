import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/screens/editor_screen.dart';

/// السحب لازم يبقى طبيعي: الإصبع ينزل ⇒ المحتوى ينزل ⇒ مربع القص يطلع.
void main() {
  test('السحب لتحت بيطلّع مربع القص (مش معكوس)', () {
    final d = EditorScreenState.cropDragDelta(const Offset(0, 100), 400, 400);
    expect(d.dy, lessThan(0));
    expect(d.dy, closeTo(-0.5, 1e-9));
  });

  test('السحب لفوق بينزّل مربع القص', () {
    final d = EditorScreenState.cropDragDelta(const Offset(0, -100), 400, 400);
    expect(d.dy, greaterThan(0));
  });

  test('السحب لليمين بيحرّك المربع يمين', () {
    final d = EditorScreenState.cropDragDelta(const Offset(100, 0), 400, 400);
    expect(d.dx, closeTo(0.5, 1e-9));
  });

  test('مقاس صفر مبيقسّمش على صفر', () {
    expect(EditorScreenState.cropDragDelta(const Offset(10, 10), 0, 0), Offset.zero);
  });
}

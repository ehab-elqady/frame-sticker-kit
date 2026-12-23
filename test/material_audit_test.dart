import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/screens/home_screen.dart';
import 'package:laqta/screens/pick_screen.dart';
import 'package:laqta/screens/preview_screen.dart';
import 'package:laqta/screens/save_sheet.dart';
import 'package:laqta/theme.dart';

/// فحص آلي: كل شاشة لازم يبقى تحتها Material ancestor، وإلا بتطلع سودا.
/// بنلف على كل شاشة بنفسها وبنتأكد إن فيه Material في الشجرة.
Future<void> _audit(WidgetTester tester, String name, Widget screen) async {
  await tester.pumpWidget(MaterialApp(theme: T.theme(), home: screen));
  await tester.pump(const Duration(milliseconds: 50));
  final materials = find.byType(Material);
  expect(materials, findsWidgets, reason: '$name: مفيش Material في الشجرة');
  expect(tester.takeException(), isNull, reason: '$name: استثناء أثناء الرسم');
}

void main() {
  testWidgets('كل شاشة تحت Material', (tester) async {
    await _audit(tester, 'HomeScreen', const HomeScreen());
    await _audit(tester, 'PickScreen', const PickScreen());
    await _audit(
      tester,
      'SaveSheet',
      const SaveSheet(
        webpPath: '/tmp/none.webp', opusPath: null, durationMs: 1000),
    );
    await _audit(
      tester,
      'PreviewScreen',
      const PreviewScreen(
        framePath: null,
        webpPath: '/tmp/none.webp',
        opusPath: null,
        durationMs: 1000,
        note: 'بدون صوت',
      ),
    );
  });
}

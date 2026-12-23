import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/screens/home_screen.dart';
import 'package:laqta/screens/pick_screen.dart';
import 'package:laqta/screens/save_sheet.dart';
import 'package:laqta/theme.dart';
import 'package:laqta/widgets/sticker_result.dart';

/// فحص آلي: كل شاشة لازم يبقى تحتها Material ancestor، وإلا بتطلع سودا.
Future<void> _audit(WidgetTester tester, String name, Widget screen) async {
  await tester.pumpWidget(MaterialApp(theme: T.theme(), home: Scaffold(body: screen)));
  await tester.pump(const Duration(milliseconds: 50));
  expect(find.byType(Material), findsWidgets, reason: '$name: مفيش Material في الشجرة');
  expect(tester.takeException(), isNull, reason: '$name: استثناء أثناء الرسم');
}

void main() {
  testWidgets('كل شاشة تحت Material', (tester) async {
    await _audit(tester, 'HomeScreen', const HomeScreen());
    await _audit(tester, 'PickScreen', const PickScreen());
    await _audit(
      tester,
      'SaveSheet',
      SaveSheet(
        webpPath: '/tmp/none.webp',
        opusPath: null,
        durationMs: 1000,
        onSaved: (_) {},
        onCancel: () {},
      ),
    );
    await _audit(
      tester,
      'StickerResultView',
      StickerResultView(
        webpPath: '/tmp/none.webp',
        framePath: null,
        opusPath: null,
        durationMs: 1000,
        note: '',
        onAddToWhatsApp: () {},
        onNewPack: () {},
        onBackToEdit: () {},
      ),
    );
  });
}

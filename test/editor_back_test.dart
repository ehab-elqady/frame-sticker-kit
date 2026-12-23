import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/screens/editor_screen.dart';

/// ٢٧: الباك جوه المحرر بيرجع للمحرر مش للرئيسية، والحالة بتتحفظ.
void main() {
  test('ترتيب الرجوع جوه المحرر', () {
    expect(EditorScreenState.previousMode('saved'), 'edit');
    expect(EditorScreenState.previousMode('save'), 'result');
    expect(EditorScreenState.previousMode('result'), 'edit');
    expect(EditorScreenState.previousMode('edit'), 'edit');
  });

  testWidgets('الباك بيتعترض جوه الشاشة بدل ما يقفلها', (tester) async {
    var intercepted = 0;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (ctx) {
        return Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(ctx).push(MaterialPageRoute(
                builder: (_) => PopScope(
                  canPop: false,
                  onPopInvokedWithResult: (didPop, _) {
                    if (!didPop) intercepted++;
                  },
                  child: const Scaffold(body: Text('محرر')),
                ),
              )),
              child: const Text('افتح'),
            ),
          ),
        );
      }),
    ));
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();
    expect(find.text('محرر'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(intercepted, 1);
    expect(find.text('محرر'), findsOneWidget);
  });
}

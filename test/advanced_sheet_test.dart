import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/ffmpeg_tools.dart';
import 'package:laqta/screens/editor_screen.dart';
import 'package:laqta/theme.dart';

/// بند ٣: التكبير بإصبعين هو الأساس — مفيش سلايدر في المسار الأساسي،
/// وأدوات الضبط الدقيق في شيت «متقدم».
void main() {
  testWidgets('السلايدر مش في الشاشة، وبيظهر في «متقدم»', (tester) async {
    FfmpegTools.disabled = true;
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: const EditorScreen(imagePath: 'test/fixtures/photo.png'),
      ));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 700));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('box-size')), findsNothing,
        reason: 'مفيش سلايدر في المسار الأساسي');

    await tester.tap(find.textContaining('تكبير').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('box-size')), findsOneWidget,
        reason: 'الأدوات الدقيقة بقت في شيت متقدم');
    expect(find.text('متقدم'), findsWidgets);

    await tester.binding.setSurfaceSize(null);
  });
}

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/screens/editor_screen.dart';
import 'package:laqta/theme.dart';

/// مراقب تنقّل — بيعدّ أي push أو pop بيحصل.
class _NavObserver extends NavigatorObserver {
  final pushes = <Route<dynamic>>[];
  final pops = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushes.add(route);
    super.didPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pops.add(route);
    super.didPop(route, previousRoute);
  }
}

Future<void> _loadFonts() async {
  final bytes = File('test/fonts/NotoSansArabic-Regular.ttf').readAsBytesSync();
  // بنسجّل الخط تحت اسم Ahem (خط التست الافتراضي) عشان النص العربي يظهر في الصورة.
  for (final family in const ['NotoArabic', 'Ahem', 'Roboto', 'sans-serif']) {
    final loader = FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
}

ThemeData _themeWithArabicFont() {
  final base = T.theme();
  const fam = TextStyle(fontFamily: 'NotoArabic');
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'NotoArabic'),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'NotoArabic'),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        textStyle: fam.copyWith(fontSize: 17, fontWeight: FontWeight.w800),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        textStyle: fam.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
  );
}

void main() {
  testWidgets('الحفظ بيعرض النتيجة في نفس الشاشة — مفيش أي Navigator', (tester) async {
    await _loadFonts();
    final tmp = Directory.systemTemp.createTempSync('laqta_result');
    final webp = File('${tmp.path}/a.webp')
      ..writeAsBytesSync(File('test/fixtures/frame.png').readAsBytesSync());

    final obs = _NavObserver();
    final shotKey = GlobalKey();

    await tester.pumpWidget(MaterialApp(
      theme: _themeWithArabicFont(),
      navigatorObservers: [obs],
      home: RepaintBoundary(
        key: shotKey,
        child: EditorScreen(
          videoPath: '${tmp.path}/none.mp4',
          testSave: () async =>
              (webp: webp.path, frame: webp.path, opus: null, ms: 2000, note: ''),
        ),
      ),
    ));
    await tester.pump();

    // الماتيريال أب بيعمل push لراوت البداية — ده الأساس اللي بنقارن بيه.
    final baseline = obs.pushes.length;

    await tester.tap(find.text('حفظ الستيكر'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    // وقت بسيط للرسم قبل التصوير
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
    expect(find.text('الصورة مش ظاهرة'), findsNothing,
        reason: 'صورة أول إطار اتفكت للعرض');

    expect(tester.takeException(), isNull, reason: 'مفيش استثناء أثناء الحفظ');
    expect(obs.pushes.length, baseline,
        reason: 'الحفظ مفتحش أي شاشة — ولا pushNamed ولا MaterialPageRoute');
    expect(obs.pops, isEmpty, reason: 'الحفظ مقفلش أي شاشة');
    expect(find.byKey(const Key('result-view')), findsOneWidget,
        reason: 'واجهة النتيجة ظهرت في نفس الشاشة');
    expect(find.text('الستيكر جاهز'), findsOneWidget);
    expect(find.text('إضافة لواتساب'), findsOneWidget);
    expect(find.text('حفظ في حزمة تانية'), findsOneWidget);
    expect(find.text('رجوع للتعديل'), findsOneWidget);

    // صورة الواجهة من الاختبار نفسه (مفيش جهاز هنا).
    await tester.runAsync(() async {
      final boundary = shotKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('/tmp/result-view.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
    expect(File('/tmp/result-view.png').existsSync(), isTrue);

    await tester.tap(find.text('إضافة لواتساب'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(obs.pushes.length, baseline, reason: 'شاشة الحفظ كمان جوه نفس الشاشة');
    expect(find.byKey(const Key('save-view')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('رجوع'));
    await tester.pump();
    expect(find.byKey(const Key('result-view')), findsOneWidget);
    expect(obs.pushes.length, baseline);
  }, timeout: const Timeout(Duration(seconds: 60)));
}

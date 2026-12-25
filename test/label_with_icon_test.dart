import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:laqta/widgets/label_with_icon.dart';

/// بند ١٠: الأيقونة والنص عنصرين منفصلين في Row — مش نص مدموج بإيموجي.
void main() {
  testWidgets('أيقونة + نص كعنصرين، والأيقونة قبل النص في RTL', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Center(
            child: LabelWithIcon(
              icon: const FaIcon(FontAwesomeIcons.scissors),
              label: 'استبعاد',
            ),
          ),
        ),
      ),
    ));
    expect(find.byType(FaIcon), findsOneWidget);
    expect(find.text('استبعاد'), findsOneWidget);
    final iconX = tester.getCenter(find.byType(FaIcon)).dx;
    final textX = tester.getCenter(find.text('استبعاد')).dx;
    expect(iconX, greaterThan(textX), reason: 'في RTL الأيقونة على اليمين');
  });

  testWidgets('النص الطويل بيتقصّر في سطر واحد', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 120,
          child: LabelWithIcon(
            icon: const Icon(Icons.cut),
            label: 'نص طويل جدا جدا جدا جدا جدا جدا',
          ),
        ),
      ),
    ));
    final t = tester.widget<Text>(find.byType(Text).first);
    expect(t.maxLines, 1);
    expect(t.overflow, TextOverflow.ellipsis);
  });
}

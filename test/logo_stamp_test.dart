import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/app_info.dart';
import 'package:laqta/license.dart';
import 'package:laqta/fixed_text.dart';
import 'package:laqta/logo_stamp.dart';
import 'package:laqta/text_png.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// بند ١٠ — الشعار: أيقونة التطبيق + «لقطة» في الركن المقابل للنص الثابت.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppInfo.i.resetForTests();
    FixedText.i.resetForTests();
  });

  test('الشعار في الركن المقابل لكل موضع من الـ٩', () {
    // افتراضي: النص تحت يمين (٠.٨٢، ٠.٨٨) ⇒ الشعار فوق شمال.
    final corner = LogoStamp.cornerFor(FixedText.positions[8]);
    expect(corner.dx, lessThan(0.5));
    expect(corner.dy, lessThan(0.5));

    // النص فوق شمال ⇒ الشعار تحت يمين.
    final other = LogoStamp.cornerFor(FixedText.positions[0]);
    expect(other.dx, greaterThan(0.5));
    expect(other.dy, greaterThan(0.5));

    // الوسط ⇒ الوسط.
    final mid = LogoStamp.cornerFor(FixedText.positions[4]);
    expect(mid.dx, closeTo(0.5, 0.001));
    expect(mid.dy, closeTo(0.5, 0.001));

    // كل موضع ليه ركن مقابل، ومفيش موضعين ليهم نفس الركن.
    final corners = FixedText.positions.map(LogoStamp.cornerFor).toSet();
    expect(corners.length, 9);
  });

  test('مفيش نص ومفيش شعار ⇒ مفيش صورة', () async {
    final img = await TextOverlay.image(const [], w: 64, h: 64);
    expect(img, isNull);
  });

  test('الشعار لوحده بيعمل صورة، وبيرسم في الركن المقابل', () async {
    final icon = await LogoStamp.loadIcon();
    expect(icon, isNotNull, reason: 'أيقونة التطبيق موجودة في assets/logo.png');

    const size = 256;
    final img = await TextOverlay.image(
      const [],
      w: size,
      h: size,
      extra: (c, s) => LogoStamp.paint(
        c,
        s,
        icon: icon!,
        corner: LogoStamp.cornerFor(FixedText.positions[8]),
      ),
    );
    expect(img, isNotNull);

    final data = await img!.toByteData(format: ui.ImageByteFormat.rawRgba);
    final bytes = data!.buffer.asUint8List();
    int alphaAt(int x, int y) => bytes[(y * size + x) * 4 + 3];

    // فوق شمال (الركن المقابل للنص تحت يمين): فيه بكسلات معتمة.
    var topLeft = 0;
    for (var y = 0; y < 80; y++) {
      for (var x = 0; x < 80; x++) {
        if (alphaAt(x, y) > 0) topLeft++;
      }
    }
    expect(topLeft, greaterThan(50), reason: 'الشعار مرسوم فوق شمال');

    // تحت يمين (مكان النص الثابت): فاضي.
    var bottomRight = 0;
    for (var y = size - 80; y < size; y++) {
      for (var x = size - 80; x < size; x++) {
        if (alphaAt(x, y) > 0) bottomRight++;
      }
    }
    expect(bottomRight, 0, reason: 'مكان النص الثابت مش بيتغطاش بالشعار');
  });

  test('الشعار مفعّل ⇒ سطر حقوق التطبيق بيتزوّد مع الستيكر الجديد', () async {
    // مدفوعة = السويتش بيتحكم. في المجانية الشعار إجباري (بند ١٠ من ٢٣/١٢).
    await License.i.setPaid(true);
    await AppInfo.i.setRights('الفيديو مش ملكي');
    await AppInfo.i.setLogoOn(false);
    expect(AppInfo.i.rightsWithApp, 'الفيديو مش ملكي');
    await AppInfo.i.setLogoOn(true);
    expect(AppInfo.i.rightsWithApp, contains(AppInfo.appRightsLine));
    expect(AppInfo.i.logoOn, isTrue);
  });
}

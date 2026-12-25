import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/app_info.dart';
import 'package:laqta/license.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// بند ١٠ (٢٣/١٢): المجانية = الشعار إجباري · المدفوعة = اختياري.
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await License.i.load();
    await AppInfo.i.load();
  });

  test('مجانية: الشعار شغال حتى لو المستخدم قافله', () async {
    await License.i.setPaid(false);
    await AppInfo.i.setLogoOn(false);
    expect(License.i.logoForced, isTrue);
    expect(AppInfo.i.logoOn, isTrue, reason: 'الشعار إجباري في المجانية');
  });

  test('مدفوعة: اختيار المستخدم هو اللي يحدد', () async {
    await License.i.setPaid(true);
    await AppInfo.i.setLogoOn(false);
    expect(License.i.logoForced, isFalse);
    expect(AppInfo.i.logoOn, isFalse, reason: 'المدفوعة بتسمح بإطفاء الشعار');

    await AppInfo.i.setLogoOn(true);
    expect(AppInfo.i.logoOn, isTrue);
  });

  test('الاختيار بيتحفظ ويرجع بعد reload', () async {
    await License.i.setPaid(true);
    await License.i.load();
    expect(License.i.paid, isTrue);
    await License.i.setPaid(false);
    await License.i.load();
    expect(License.i.paid, isFalse);
  });

  test('حقوق التطبيق بتتحفظ مع الستيكر لما الشعار شغال', () async {
    await License.i.setPaid(false);
    expect(AppInfo.i.rightsWithApp, contains('لقطة'),
        reason: 'النسخة المجانية بتحط سطر حقوق التطبيق');
  });
}

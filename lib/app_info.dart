import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'license.dart';

/// الوصف والحقوق: نصين ثابتين بيتكتبوا مرة، وبيتحفظوا **مع كل ستيكر جديد**
/// وقت إنشائه، وبيظهروا في معلومات الستيكر جوه الحزمة.
/// الستيكرات القديمة مش بتتغير — الحقول الجديدة بتتقرا فاضية لو مش موجودة.
class AppInfo extends ChangeNotifier {
  AppInfo._();
  static final AppInfo i = AppInfo._();

  static const _kDesc = 'info_description';
  static const _kRights = 'info_rights';
  static const _kLogo = 'info_logo_on';

  /// رقم النسخة الظاهر في الإعدادات — مصدر واحد. متطابق مع `pubspec.yaml`
  /// (test/app_info_test.dart بيتأكد)، و`appBuildNumber` هو اللي الـCI بيحطه.
  static const appVersion = '1.0.24';
  static const appBuildNumber = 25;
  static const versionLabel = '$appVersion ($appBuildNumber)';

  /// سطر حقوق التطبيق — بيتزوّد لوحده لما الشعار يكون شغال.
  static const appRightsLine = 'الصور من تطبيق لقطة — الحقوق محفوظة لأصحابها.';

  String _description = '';
  String _rights = '';
  bool _logoOn = false;

  String get description => _description;
  String get rights => _rights;

  /// هل الشعار شغال؟ في النسخة المجانية إجباري (بند ١٠ من ٢٣/١٢)،
  /// وفي المدفوعة بيتبع اختيار المستخدم.
  bool get logoOn => _logoOn || License.i.logoForced;

  /// الحقوق زي ما بتتحفظ: النص + سطر التطبيق لو الشعار شغال.
  String get rightsWithApp {
    final r = _rights.trim();
    // بيتبع الشعار الفعلي (logoOn) مش سويتش المستخدم، عشان في النسخة
    // المجانية الشعار إجباري وسطر الحقوق لازم يروح معاه.
    if (!logoOn) return r;
    return r.isEmpty ? appRightsLine : '$r\n$appRightsLine';
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _description = p.getString(_kDesc) ?? '';
    _rights = p.getString(_kRights) ?? '';
    _logoOn = p.getBool(_kLogo) ?? false;
    notifyListeners();
  }

  Future<void> setDescription(String v) async {
    if (v == _description) return;
    _description = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(_kDesc, v);
  }

  Future<void> setRights(String v) async {
    if (v == _rights) return;
    _rights = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(_kRights, v);
  }

  Future<void> setLogoOn(bool v) async {
    if (v == _logoOn) return;
    _logoOn = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kLogo, v);
  }

  /// للاختبارات: بترجّع القيم الافتراضية في الذاكرة من غير كتابة.
  void resetForTests() {
    _description = '';
    _rights = '';
    _logoOn = false;
    notifyListeners();
  }
}

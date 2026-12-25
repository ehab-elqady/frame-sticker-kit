import 'package:shared_preferences/shared_preferences.dart';

/// بند ١٠ (٢٣/١٢): نسخة مجانية ونسخة مدفوعة.
/// **مفيش نظام دفع حقيقي** — ده مفتاح محلي بسيط: المجانية = الشعار ثابت على كل
/// ستيكر جديد، المدفوعة = الشعار اختياري زي ما المستخدم يحب.
class License {
  License._();
  static final License i = License._();

  static const _kPaid = 'license_paid';
  bool _paid = false;

  bool get paid => _paid;

  /// الشعار في النسخة المجانية إجباري — مفيش سويتش يطفيه.
  bool get logoForced => !_paid;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _paid = p.getBool(_kPaid) ?? false;
  }

  Future<void> setPaid(bool v) async {
    if (v == _paid) return;
    _paid = v;
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kPaid, v);
  }
}

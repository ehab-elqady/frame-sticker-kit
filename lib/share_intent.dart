import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// استقبال «مشاركة» من تطبيقات تانية (فيسبوك، واتساب، أي حاجة).
class ShareIntent {
  static const _ch = MethodChannel('laqta/share');

  /// آخر مشاركة: type = text|video، ومعاها text أو path.
  static final ValueNotifier<Map<String, String>?> latest = ValueNotifier(null);

  static void init() {
    if (kIsWeb) return; // قناة المشاركة مش موجودة على الويب
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'shared' && call.arguments is Map) {
        latest.value = Map<String, String>.from(
            (call.arguments as Map).map((k, v) => MapEntry('$k', '$v')));
      }
      return null;
    });
    _ch.invokeMethod<Map>('getInitial').then((v) {
      if (v != null) {
        latest.value = Map<String, String>.from(v.map((k, val) => MapEntry('$k', '$val')));
      }
    }).catchError((_) => null);
  }

  /// أول رابط في النص — بنفس الدالة اللي التطبيق بيستخدمها في المشاركة.
  static String? firstUrl(String text) {
    final m = RegExp(r'https?://[^\s<>"]+').firstMatch(text);
    return m?.group(0);
  }
}

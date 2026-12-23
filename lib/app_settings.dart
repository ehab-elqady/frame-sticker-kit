import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// إعدادات التطبيق: المظهر (فاتح/غامق/حسب النظام) واللغة (عربي/إنجليزي).
/// بتتحفظ في SharedPreferences وبتبلّغ الواجهة بالتغيير فورًا.
class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final AppSettings i = AppSettings._();

  static const _kMode = 'theme_mode';
  static const _kLang = 'lang';

  ThemeMode _mode = ThemeMode.system;
  String _lang = 'ar';

  ThemeMode get mode => _mode;

  /// 'ar' أو 'en'
  String get lang => _lang;

  bool get isArabic => _lang == 'ar';

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final m = p.getString(_kMode);
    _mode = switch (m) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    _lang = p.getString(_kLang) ?? 'ar';
  }

  Future<void> setMode(ThemeMode m) async {
    if (m == _mode) return;
    _mode = m;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(_kMode, switch (m) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
  }

  Future<void> setLang(String l) async {
    if (l == _lang) return;
    _lang = l;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(_kLang, l);
  }

  /// للنظام: هل الوضع الغامق فعّال دلوقتي؟
  bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;
}

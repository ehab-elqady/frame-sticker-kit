import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'text_overlay.dart';

/// النص الثابت: نص واحد بيتحط تلقائيًا على **كل ستيكر جديد** لحظة فتح المحرر.
/// بعد كده هو زي أي نص تاني: المستخدم يقدر يحرّكه أو يمسحه، واللي بيتحفظ
/// في الستيكر هو اللي شايفه في المعاينة (نفس مسار الرسم).
/// النص مش بيتطبّق على الستيكرات القديمة أبدًا.
class FixedText extends ChangeNotifier {
  FixedText._();
  static final FixedText i = FixedText._();

  static const _kOn = 'fx_on';
  static const _kText = 'fx_text';
  static const _kSize = 'fx_size';
  static const _kColor = 'fx_color';
  static const _kPos = 'fx_pos';

  /// أصغر وأكبر حجم (نسبة من عرض الستيكر) — نفس مدى السحب في المحرر.
  static const minSize = 0.05;
  static const maxSize = 0.45;

  bool _enabled = false;
  String _text = '';
  double _size = 0.12;
  int _colorValue = 0xFFFFD84D;
  int _posIndex = 8; // ٨ = تحت يمين (الافتراضي اللي اتفق عليه)

  bool get enabled => _enabled;
  String get text => _text;
  double get size => _size;
  Color get color => Color(_colorValue);
  int get colorValue => _colorValue;
  int get posIndex => _posIndex;
  Offset get pos => positions[_posIndex.clamp(0, positions.length - 1)];

  /// النص شغّال فعلًا؟ (مفعّل وفيه حروف)
  bool get active => _enabled && _text.trim().isNotEmpty;

  /// الـ٩ مواضع: مركز كل خانة في شبكة ٣×٣ (نسبة من مقاس الستيكر).
  static const positions = <Offset>[
    Offset(0.18, 0.12), Offset(0.50, 0.12), Offset(0.82, 0.12),
    Offset(0.18, 0.50), Offset(0.50, 0.50), Offset(0.82, 0.50),
    Offset(0.18, 0.88), Offset(0.50, 0.88), Offset(0.82, 0.88),
  ];

  /// تحويل النص الثابت لطبقة نص عادية — أو null لو مش شغّال.
  StickerText? toStickerText() => active
      ? StickerText(
          text: _text.trim(),
          color: color,
          size: _size.clamp(minSize, maxSize),
          pos: pos,
        )
      : null;

  /// للاختبارات بس: بترجّع القيم الافتراضية في الذاكرة **من غير** ما تكتب في التخزين،
  /// عشان نقدر نتأكد إن [load] بيرجّع المحفوظ فعلًا.
  void resetForTests() {
    _enabled = false;
    _text = '';
    _size = 0.12;
    _colorValue = 0xFFFFD84D;
    _posIndex = 8;
    notifyListeners();
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _enabled = p.getBool(_kOn) ?? false;
    _text = p.getString(_kText) ?? '';
    _size = (p.getDouble(_kSize) ?? 0.12).clamp(minSize, maxSize);
    _colorValue = p.getInt(_kColor) ?? 0xFFFFD84D;
    final i = p.getInt(_kPos) ?? 8;
    _posIndex = i.clamp(0, positions.length - 1);
    notifyListeners();
  }

  Future<void> setEnabled(bool v) async {
    if (v == _enabled) return;
    _enabled = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kOn, v);
  }

  Future<void> setText(String v) async {
    if (v == _text) return;
    _text = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(_kText, v);
  }

  Future<void> setSize(double v) async {
    final c = v.clamp(minSize, maxSize);
    if (c == _size) return;
    _size = c;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setDouble(_kSize, c);
  }

  Future<void> setColor(Color c) async {
    if (c.toARGB32() == _colorValue) return;
    _colorValue = c.toARGB32();
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kColor, _colorValue);
  }

  Future<void> setPosIndex(int i) async {
    final c = i.clamp(0, positions.length - 1);
    if (c == _posIndex) return;
    _posIndex = c;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kPos, c);
  }
}

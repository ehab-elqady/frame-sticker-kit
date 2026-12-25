import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/theme.dart';
import 'package:laqta/ui_state.dart';

/// بند ١٠: لون الزر بيتبع حالته، وكل حالة مقروءة ≥4.5:1 في الوضعين.
double _lum(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double ratio(Color a, Color b) {
  final l1 = _lum(a), l2 = _lum(b);
  final hi = math.max(l1, l2), lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final pal in [Pal.light, Pal.darkPal]) {
    final name = pal.dark ? 'غامق' : 'فاتح';
    for (final st in BtnState.values) {
      test('زر ${st.name} في الوضع $name مقروء', () {
        final c = btnColors(pal, st);
        final r = ratio(c.bg, c.fg);
        expect(r, greaterThanOrEqualTo(4.5), reason: 'النسبة $r');
      });
    }

    test('الحالات مختلفة عن بعضها في الوضع $name', () {
      // idle وworking نفس لون الأكشن بالتصميم، فالمتوقع ٤ ألوان مش ٥.
      final bgs = BtnState.values.map((s) => btnColors(pal, s).bg.toARGB32()).toSet();
      expect(bgs.length, BtnState.values.length - 1,
          reason: 'success/error/disabled لازم يختلفوا عن لون الأكشن وعن بعض');
    });
  }

  test('idle وworking نفس لون الأكشن', () {
    expect(btnColors(Pal.light, BtnState.idle).bg, Pal.light.pill);
    expect(btnColors(Pal.light, BtnState.working).bg, Pal.light.pill);
  });
}

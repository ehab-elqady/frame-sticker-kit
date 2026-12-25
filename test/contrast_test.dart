import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/theme.dart';

/// WCAG: تباين النص العادي ≥ 4.5:1. بنقيس كل زوج ألوان مستخدم فعلًا.
double _lin(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();

double _lum(Color c) => 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b);

double ratio(Color a, Color b) {
  final la = _lum(a), lb = _lum(b);
  final hi = math.max(la, lb), lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

void _check(String name, Color fg, Color bg, {double min = 4.5}) {
  final r = ratio(fg, bg);
  // ignore: avoid_print
  print('CONTRAST $name = ${r.toStringAsFixed(2)}');
  expect(r, greaterThanOrEqualTo(min),
      reason: '$name تباينه ${r.toStringAsFixed(2)} أقل من $min');
}

void main() {
  for (final e in {'فاتح': Pal.light, 'غامق': Pal.darkPal}.entries) {
    final p = e.value;
    test('تباين نصوص الثيم ${e.key}', () {
      _check('${e.key}: text/bg', p.text, p.bg);
      _check('${e.key}: text/surface', p.text, p.surface);
      _check('${e.key}: text/surface2', p.text, p.surface2);
      _check('${e.key}: muted/bg', p.muted, p.bg);
      _check('${e.key}: muted/surface', p.muted, p.surface);
      _check('${e.key}: onPill/pill', p.onPill, p.pill);
      _check('${e.key}: accentOnPill/pill', p.accentOnPill, p.pill, min: 4.5);
    });
  }
}

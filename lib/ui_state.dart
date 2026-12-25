import 'dart:ui' show Color;

import 'theme.dart';

/// بند ١٠: حالة الزر هي اللي بتحدد لونه — قاعدة واحدة لكل الأزرار في التطبيق.
/// idle/working = لون الأكشن (pill) · success = أخضر · error = أحمر · disabled = رمادي.
enum BtnState { idle, working, success, error, disabled }

/// ألوان الزر لحالته. النسبة مضمونة ≥4.5:1 في الوضعين (test/ui_state_test.dart).
({Color bg, Color fg}) btnColors(Pal p, BtnState s) {
  switch (s) {
    case BtnState.idle:
    case BtnState.working:
      return (bg: p.pill, fg: p.onPill);
    case BtnState.success:
      return p.dark
          ? (bg: const Color(0xFF12351F), fg: const Color(0xFF9BF0B4))
          : (bg: const Color(0xFF1B7F4B), fg: const Color(0xFFFFFFFF));
    case BtnState.error:
      return p.dark
          ? (bg: const Color(0xFF4A1512), fg: const Color(0xFFFFB4AB))
          : (bg: const Color(0xFFB3261E), fg: const Color(0xFFFFFFFF));
    case BtnState.disabled:
      return p.dark
          ? (bg: const Color(0xFF23262B), fg: const Color(0xFFA9AFB6))
          : (bg: const Color(0xFFE5E7EB), fg: const Color(0xFF4B5563));
  }
}

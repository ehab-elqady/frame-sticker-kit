import 'package:flutter/material.dart';

import 'ui_state.dart';
import 'widgets/label_with_icon.dart';

/// هوية «غرفة المونتاج»: مسرح غامق للفيديو + بيج للأدوات + أحمر أساسي واحد.
class T {
  // النظام المعتمد: أسود #111214 · أبيض #FFFFFF · أصفر #FFD84D.
  static const ink = Color(0xFF111214);
  static const ink2 = Color(0xFF1A1C1F);
  static const red = Color(0xFFFFD84D); // الأصفر = لون الأكشن
  static const beige = Color(0xFFF7F7F8);
  static const beigeDeep = Color(0xFFE9EBEF);
  static const muted = Color(0xFF6B7280);

  static const display = TextStyle(
    fontSize: 34,
    height: 1.1,
    fontWeight: FontWeight.w800,
    color: beige,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const h1 = TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ink);
  static const h2 = TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ink);
  static const body = TextStyle(fontSize: 15, height: 1.45, color: ink);
  static const small = TextStyle(fontSize: 13, height: 1.4, color: muted);
  static const onDark = TextStyle(fontSize: 15, height: 1.45, color: beige);
  static const onDarkSmall = TextStyle(fontSize: 13, height: 1.4, color: Color(0xFFB99C86));
  static const num = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w800,
    color: ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static ThemeData theme() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: ink,
      colorScheme: base.colorScheme.copyWith(
        primary: red,
        secondary: red,
        surface: ink2,
      ),
      textTheme: base.textTheme.apply(bodyColor: beige, displayColor: beige),
      sliderTheme: base.sliderTheme.copyWith(
        activeTrackColor: red,
        inactiveTrackColor: const Color(0xFF3A2C27),
        thumbColor: red,
        overlayColor: red.withValues(alpha: 0.15),
        trackHeight: 6,
      ),
      // شكل أزرار واحد في كل التطبيق — الخط نفسه بتاع الثيم (مهم للعربي).
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: beige,
        contentTextStyle: TextStyle(color: ink, fontWeight: FontWeight.w600),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

/// زر أحمر أساسي — واحد بس في كل شاشة.
class RedButton extends StatelessWidget {
  const RedButton(this.label,
      {super.key, this.onTap, this.busy = false, this.icon, this.iconWidget});
  final String label;
  final VoidCallback? onTap;
  final bool busy;
  final IconData? icon;
  final Widget? iconWidget;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !busy;
    return SizedBox(
      height: 54,
      width: double.infinity,
      child: FilledButton(
        onPressed: enabled ? onTap : null,
        style: FilledButton.styleFrom(
          backgroundColor: T.ink,
          // كان أبيض على ink@35% = 1.96 فوق خلفية فاتحة. دلوقتي خلفية صلبة
          // ونص باهت مقروء: 6.10 في الفاتح.
          disabledBackgroundColor: const Color(0xFFE5E7EB),
          disabledForegroundColor: const Color(0xFF4B5563),
          foregroundColor: Colors.white,
          shape: const StadiumBorder(),
        ),
        child: busy
            ? const SizedBox(
                height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
            : LabelWithIcon(
                icon: iconWidget ??
                    (icon == null ? const SizedBox.shrink() : Icon(icon, size: 20, color: Colors.white)),
                label: label,
                gap: (iconWidget ?? icon) == null ? 0 : 8,
              ),
      ),
    );
  }
}

/// زر ثانوي فاتح — كل الأفعال التانية نص أو زر بيج، مش أحمر.
class SoftButton extends StatelessWidget {
  const SoftButton(this.label,
      {super.key, this.onTap, this.icon, this.iconWidget, this.dark = false});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Widget? iconWidget;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? T.beige : T.ink;
    final bg = dark ? T.ink2 : T.beigeDeep;
    return SizedBox(
      height: 50,
      width: double.infinity,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          shape: const StadiumBorder(),
        ),
        child: LabelWithIcon(
          icon: iconWidget ?? (icon == null ? const SizedBox.shrink() : Icon(icon, size: 20, color: fg)),
          label: label,
          gap: (iconWidget ?? icon) == null ? 0 : 8,
        ),
      ),
    );
  }
}

/// عنوان شاشة داخل لوحة بيج.
class SheetTitle extends StatelessWidget {
  const SheetTitle(this.text, {super.key, this.sub});
  final String text;
  final String? sub;
  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(text, style: T.h1),
      if (sub != null) ...[const SizedBox(height: 6), Text(sub!, style: T.small)],
    ]);
  }
}

/// ألوان النظام البصري الجديد (فاتح/غامق) — مطابقة لملف التصميم.
class Pal {
  const Pal({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.text,
    required this.muted,
    required this.line,
    required this.pill,
    required this.onPill,
    required this.accent,
    required this.lineStrong,
    required this.error,
    required this.ok,
    required this.disabledText,
    required this.dark,
  });

  final Color bg, surface, surface2, text, muted, line, pill, onPill, accent;

  /// لون أي أيقونة/نص أصفر فوق زر pill — الأصفر على أبيض غير مقروء (1.29:1).
  Color get accentOnPill => dark ? const Color(0xFF111214) : accent;

  /// حد وظيفي (حقل إدخال، زر، حدود بتحدد عنصر) — لازم ≥3:1 مع الخلفية.
  /// [line] باقي للحدود الزخرفية والفواصل.
  final Color lineStrong;

  /// نص خطأ — يقرأ في الوضعين.
  final Color error;

  /// نص نجاح/مكتمل — أخضر مقروء في الوضعين.
  final Color ok;

  /// نص زر معطّل: مقروء لكن باهت.
  final Color disabledText;

  /// لون الرسم/الأيقونة التعبيرية (مش نص): أصفر في الغامق، أسود في الفاتح.
  /// الأصفر على أبيض = 1.29:1 فمينفعش يبقى علامة وظيفية في الوضع الفاتح.
  Color get mark => dark ? accent : pill;

  /// نص/أيقونة فوق [mark].
  Color get onMark => dark ? pill : onPill;

  /// خلفية خفيفة حوالين [mark].
  Color get markBg => dark ? accent.withValues(alpha: 0.16) : pill.withValues(alpha: 0.08);
  final bool dark;

  static const light = Pal(
    bg: Color(0xFFFFFFFF),
    surface: Color(0xFFF3F4F6),
    surface2: Color(0xFFE9EBEF),
    text: Color(0xFF111214),
    muted: Color(0xFF5E6673),
    line: Color(0xFFE5E7EB),
    lineStrong: Color(0xFF7C8288),
    error: Color(0xFFB3261E),
    ok: Color(0xFF1B7F4B),
    disabledText: Color(0xFF4B5563),
    pill: Color(0xFF111214),
    onPill: Color(0xFFFFFFFF),
    accent: Color(0xFFFFD84D),
    dark: false,
  );

  static const darkPal = Pal(
    bg: Color(0xFF0E0F11),
    surface: Color(0xFF1A1C1F),
    surface2: Color(0xFF23262B),
    text: Color(0xFFF7F7F8),
    muted: Color(0xFF9BA1A9),
    line: Color(0xFF26292E),
    lineStrong: Color(0xFF767C82),
    error: Color(0xFFFF8A80),
    ok: Color(0xFF6FD69B),
    disabledText: Color(0xFFA9AFB6),
    pill: Color(0xFFF7F7F8),
    onPill: Color(0xFF0E0F11),
    accent: Color(0xFFFFD84D),
    dark: true,
  );

  static Pal of(BuildContext c) =>
      Theme.of(c).brightness == Brightness.dark ? darkPal : light;
}

/// ثيم فاتح وثيم غامق — نفس النظام البصري اللي في التصميم.
ThemeData buildTheme(Brightness b) {
  final p = b == Brightness.dark ? Pal.darkPal : Pal.light;
  final base = ThemeData(brightness: b, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: p.bg,
    canvasColor: p.bg,
    colorScheme: base.colorScheme.copyWith(
      primary: p.pill,
      onPrimary: p.onPill,
      secondary: p.accent,
      surface: p.surface,
      onSurface: p.text,
    ),
    // الخط العربي للتطبيق كله. قبل كده Cairo كان مسجّل في pubspec وبيستخدم في
    // رسم الستيكر بس، فكل نص واجهة كان بيترسم بخط النظام (2026-12-23).
    textTheme: base.textTheme
        .apply(fontFamily: 'Cairo', bodyColor: p.text, displayColor: p.text),
    appBarTheme: AppBarTheme(
      backgroundColor: p.bg,
      foregroundColor: p.text,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.pill,
        foregroundColor: p.onPill,
        textStyle: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.text,
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    dividerColor: p.line,
  );
}

/// الزر الأساسي بلون الأكشن (أصفر) — pill بنص أسود.
class AccentButton extends StatelessWidget {
  const AccentButton(this.label, {super.key, this.onTap, this.icon, this.busy = false});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !busy;
    return SizedBox(
      height: 54,
      width: double.infinity,
      child: FilledButton(
        onPressed: enabled ? onTap : null,
        style: FilledButton.styleFrom(
          backgroundColor: T.red,
          foregroundColor: T.ink,
          // كان أصفر@40% فوق الغامق = 2.84. لون صلب: ink عليه = 9.02 في الوضعين.
          disabledBackgroundColor: const Color(0xFFC9B44A),
          disabledForegroundColor: T.ink,
          shape: const StadiumBorder(),
        ),
        child: busy
            ? const SizedBox(
                height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: T.ink))
            : Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
                Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
              ]),
      ),
    );
  }
}

/// زر pill ثانوي بالنظام الجديد (سطح رمادي/غامق، نص عادي).
class PillButton extends StatelessWidget {
  const PillButton(this.label, {super.key, this.onTap, this.icon, this.active = false});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final bg = active ? p.pill : p.surface;
    final fg = active ? p.onPill : p.text;
    return SizedBox(
      height: 46,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
          if (icon != null) ...[const SizedBox(width: 6), Icon(icon, size: 18, color: fg)],
        ]),
      ),
    );
  }
}

/// الزر الأساسي في النظام الجديد: pill كامل العرض، أسود في الفاتح وأبيض في الغامق.
class PillPrimary extends StatelessWidget {
  const PillPrimary(this.label,
      {super.key, this.onTap, this.icon, this.iconWidget, this.busy = false, this.state});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;

  /// أيقونة جاهزة (مثلاً Font Awesome) — بتاخد الأولوية على [icon].
  final Widget? iconWidget;
  final bool busy;

  /// بند ١٠: لو محدد، لون الزر بيتبع الحالة دي بدل الاشتقاق التلقائي.
  final BtnState? state;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final enabled = onTap != null && !busy;
    final st = state ?? (busy ? BtnState.working : (enabled ? BtnState.idle : BtnState.disabled));
    final c = btnColors(p, st);
    return SizedBox(
      height: 56,
      width: double.infinity,
      child: FilledButton(
        onPressed: enabled ? onTap : null,
        style: FilledButton.styleFrom(
          backgroundColor: c.bg,
          foregroundColor: c.fg,
          disabledBackgroundColor: btnColors(p, BtnState.disabled).bg,
          disabledForegroundColor: btnColors(p, BtnState.disabled).fg,
          shape: const StadiumBorder(),
        ),
        child: busy
            ? SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4, color: c.fg))
            : LabelWithIcon(
                icon: iconWidget ??
                    (icon == null ? const SizedBox.shrink() : Icon(icon, size: 20, color: c.fg)),
                label: label,
                gap: (iconWidget ?? icon) == null ? 0 : 8,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: c.fg),
              ),
      ),
    );
  }
}

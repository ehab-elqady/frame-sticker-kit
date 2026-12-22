import 'package:flutter/material.dart';

/// هوية «غرفة المونتاج»: مسرح غامق للفيديو + بيج للأدوات + أحمر أساسي واحد.
class T {
  static const ink = Color(0xFF17110F);
  static const ink2 = Color(0xFF241A17);
  static const red = Color(0xFFD7263D);
  static const beige = Color(0xFFF6E9D8);
  static const beigeDeep = Color(0xFFE7D3BA);
  static const muted = Color(0xFF7A5F50);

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
  const RedButton(this.label, {super.key, this.onTap, this.busy = false, this.icon});
  final String label;
  final VoidCallback? onTap;
  final bool busy;
  final IconData? icon;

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
          disabledBackgroundColor: T.red.withValues(alpha: 0.35),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        child: busy
            ? const SizedBox(
                height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
            : Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
                Text(label),
              ]),
      ),
    );
  }
}

/// زر ثانوي فاتح — كل الأفعال التانية نص أو زر بيج، مش أحمر.
class SoftButton extends StatelessWidget {
  const SoftButton(this.label, {super.key, this.onTap, this.icon, this.dark = false});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? T.beige : T.ink;
    final bg = dark ? const Color(0xFF2C211D) : T.beigeDeep;
    return SizedBox(
      height: 50,
      width: double.infinity,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        ]),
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

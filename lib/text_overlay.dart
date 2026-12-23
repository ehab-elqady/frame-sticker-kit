import 'dart:ui';

/// نص على الستيكر — حتى ٣ نصوص، لكل واحد لون وحجم وحد (outline) وموضع.
class StickerText {
  const StickerText({
    required this.text,
    this.color = const Color(0xFFFFD84D),
    this.size = 0.14,
    this.outline = true,
    this.pos = const Offset(0.5, 0.5),
  });

  /// النص نفسه (عربي أو إنجليزي).
  final String text;

  /// لون النص.
  final Color color;

  /// حجم الخط كنسبة من عرض الستيكر (٠.١٤ = ١٤٪).
  final double size;

  /// هل النص عربي؟ (اتجاه الرسم بيتحدد بيه)
  bool get isArabic => RegExp(r'[\u0600-\u06FF]').hasMatch(text);

  /// حد أسود حوالين الحروف.
  final bool outline;

  /// مركز النص داخل الستيكر، من ٠ لـ١ في المحورين.
  final Offset pos;

  static const maxCount = 3;

  StickerText copyWith({
    String? text,
    Color? color,
    double? size,
    bool? outline,
    Offset? pos,
  }) =>
      StickerText(
        text: text ?? this.text,
        color: color ?? this.color,
        size: size ?? this.size,
        outline: outline ?? this.outline,
        pos: pos ?? this.pos,
      );

  /// نتيجة سحب/قرصة إصبع: [accum] إزاحة السحب الكلية بالبكسل، [scale] نسبة القرصة.
  StickerText withGesture({
    required Offset basePos,
    required double baseSize,
    required double scale,
    required Offset accum,
    required double side,
  }) {
    final s = side <= 0 ? 1.0 : side;
    return copyWith(
      size: (baseSize * scale).clamp(0.05, 0.45),
      pos: Offset(
        (basePos.dx + accum.dx / s).clamp(0.0, 1.0),
        (basePos.dy + accum.dy / s).clamp(0.0, 1.0),
      ),
    );
  }

  /// لون بصيغة ffmpeg: 0xRRGGBB
  String get colorHex {
    final v = color.toARGB32() & 0xFFFFFF;
    return '0x${v.toRadixString(16).padLeft(6, '0')}';
  }

  /// فلتر drawtext لـffmpeg — المقاس النهائي 512×512 والموضع نسبي.
  /// [outSize] عرض/طول الستيكر النهائي (٥١٢).
  /// [fontFile] مسار خط على الجهاز — مطلوب على أندرويد لأن ffmpeg_kit مفيهوش fontconfig.
  String toDrawtext({int outSize = 512, String? fontFile}) {
    final fontSize = (size * outSize).round().clamp(8, outSize);
    final x = (pos.dx * outSize).round();
    final y = (pos.dy * outSize).round();
    final border = outline ? 'borderw=${(fontSize / 7).round().clamp(1, 12)}:bordercolor=black:' : '';
    final font = fontFile == null ? '' : "fontfile='${escapePath(fontFile)}':";
    return "drawtext=$font"
        "text='${escape(text)}':fontcolor=$colorHex:fontsize=$fontSize:"
        '$border'
        'x=$x-text_w/2:y=$y-text_h/2';
  }

  /// مسار الملف في فلتر ffmpeg: بيهرب `:` و`\`.
  static String escapePath(String p) =>
      p.replaceAll('\\', r'\\').replaceAll(':', r'\:');

  /// الهروب اللي ffmpeg محتاجه في drawtext.
  static String escape(String s) {
    var out = s.replaceAll('\\', r'\\');
    for (final ch in [':', "'", '%', ',', '[', ']', ';']) {
      out = out.replaceAll(ch, '\\$ch');
    }
    return out;
  }
}

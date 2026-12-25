import 'dart:io';
import 'dart:math' as math;

import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ffmpeg_kit_flutter_new_full/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/return_code.dart';

import 'crop.dart';
import 'ffmpeg_cmd.dart';
import 'segments.dart';
import 'text_overlay.dart';

/// كل أرقام واتساب هنا مأخوذة من مستنداتهم الرسمية.
class Wa {
  static const stickerMaxBytes = 500 * 1024; // WebP متحرك
  static const soundMaxBytes = 256 * 1024; // opus
  static const maxSeconds = 10;
  static const minStickers = 3;
  static const maxStickers = 30;
  static const traySize = 96;
  static const stickerSize = 512;
}

class MediaInfo {
  MediaInfo(this.durationMs, this.width, this.height);
  final int durationMs;
  final int width;
  final int height;
}

class FfmpegTools {
  /// في الاختبارات مفيش plugin حقيقي، فبنقفل المسار ده.
  static bool disabled = false;

  static Future<MediaInfo?> probe(String path) async {
    if (disabled) return null;
    final s = await FFprobeKit.getMediaInformation(path);
    final info = s.getMediaInformation();
    if (info == null) return null;
    final d = double.tryParse(info.getDuration() ?? '0') ?? 0;
    int w = 0, h = 0;
    for (final st in info.getStreams()) {
      final type = st.getType();
      if (type == 'video') {
        w = int.tryParse(st.getWidth()?.toString() ?? '0') ?? 0;
        h = int.tryParse(st.getHeight()?.toString() ?? '0') ?? 0;
        break;
      }
    }
    return MediaInfo((d * 1000).round(), w, h);
  }

  /// صورة معاينة للإطار عند زمن معين.
  static Future<String?> frame(String input, int atMs, String outPath) async {
    final cmd = '-y -ss ${(atMs / 1000).toStringAsFixed(3)} -i "$input" '
        '-frames:v 1 -vf scale=720:-2 "$outPath"';
    final s = await FFmpegKit.execute(cmd);
    final rc = await s.getReturnCode();
    return ReturnCode.isSuccess(rc) ? outPath : null;
  }

  /// سلسلة فلاتر drawtext لكل النصوص — دالة نقيّة عشان تتختبر من غير ffmpeg.
  static String drawChain(List<StickerText> texts, int outSize, String? fontFile) {
    final list = texts.where((t) => t.text.trim().isNotEmpty).take(StickerText.maxCount);
    if (list.isEmpty) return '';
    return list.map((t) => ',${t.toDrawtext(outSize: outSize, fontFile: fontFile)}').join();
  }

  /// ستيكر متحرك ٥١٢×٥١٢ WebP، ونحاول نفضل تحت ٥٠٠ ك.ب بتقليل الجودة ثم الإطارات.
  static Future<String?> buildSticker({
    required String input,
    required int startMs,
    required int durationMs,
    required CropBox crop,
    required int srcWidth,
    required int srcHeight,
    required String outPath,
    String? overlayPath,
    bool whiteStroke = false,
    List<Range> exclude = const [],
    void Function(String msg)? onLog,
  }) async {
    if (disabled) return null;
    final b = crop;
    onLog?.call('قص ${b.w}x${b.h} من (${b.x},${b.y})');
    final secs = (durationMs / 1000).toStringAsFixed(3);
    final start = (startMs / 1000).toStringAsFixed(3);
    // بند ٤: فترات مستبعدة. لو فيه استبعاد، منقدرش نستخدم -ss/-t (بيقص
    // مقطع واحد) فبنسيب المصدر كامل ونختار الفترات بفلتر select.
    final segs = keepSegments(
        startMs: startMs, endMs: startMs + durationMs, excluded: exclude);
    final selFilter = exclude.isEmpty ? '' : keepSegmentsFilter(segs);
    final span = '-ss $start -t $secs -i "$input" ';
    final src = selFilter.isEmpty ? span : '-i "$input" ';

    for (final attempt in const [
      [60, 15],
      [45, 15],
      [35, 12],
      [25, 10],
    ]) {
      final q = attempt[0], fps = attempt[1];
      onLog?.call('بنجرّب جودة $q و$fps إطار/ث');
      final cmd = '-y $src'
          '${overlayPath == null ? '' : '-loop 1 -i "$overlayPath" '}'
          '-filter_complex "$selFilter${_vf(b, overlayPath, fps: fps, whiteStroke: whiteStroke)}" -map "[v]" '
          '-c:v libwebp_anim -lossless 0 -q:v $q -compression_level 4 -loop 0 -an "$outPath"';
      final s = await FFmpegKit.execute(cmd);
      final rc = await s.getReturnCode();
      if (!ReturnCode.isSuccess(rc)) {
        onLog?.call('الترميز فشل');
        return null;
      }
      final f = File(outPath);
      if (!f.existsSync()) return null;
      if (f.lengthSync() <= Wa.stickerMaxBytes) return outPath;
      onLog?.call('الحجم ${(f.lengthSync() / 1024).round()} ك.ب — بنقلّل');
    }
    return null;
  }

  /// أبعاد الصورة الحرة: أطول ضلع ١٢٨٠ (ثابت، مش إعداد).
  static ({int w, int h}) freePngSize(CropBox b, {int maxSide = 1280}) {
    final w = math.max(1, b.w), h = math.max(1, b.h);
    if (w >= h) return (w: maxSide, h: math.max(1, (maxSide * h / w).round()));
    return (w: math.max(1, (maxSide * w / h).round()), h: maxSide);
  }

  /// أمر PNG حر بالمقاس — دالة نقيّة عشان تتختبر.
  static String freePngCommand({
    required String input,
    required CropBox crop,
    required String outPath,
    String? overlayPath,
    int maxSide = 1280,
  }) {
    final b = crop;
    final s = freePngSize(b, maxSide: maxSide);
    return '-y -i "$input" ${overlayPath == null ? '' : '-i "$overlayPath" '}-frames:v 1 '
        '-filter_complex "${_vf(b, overlayPath, outW: s.w, outH: s.h)}" -map "[v]" '
        '-c:v png -pix_fmt rgba "$outPath"';
  }

  /// تصدير PNG حر (بشفافية لو فيه حشو).
  static Future<String?> exportFreePng({
    required String input,
    required CropBox crop,
    required String outPath,
    String? overlayPath,
    int maxSide = 1280,
  }) async {
    if (disabled) return null;
    final cmd = freePngCommand(
        input: input, crop: crop, outPath: outPath, overlayPath: overlayPath, maxSide: maxSide);
    final s = await FFmpegKit.execute(cmd);
    final rc = await s.getReturnCode();
    if (!ReturnCode.isSuccess(rc)) return null;
    return File(outPath).existsSync() ? outPath : null;
  }

  /// سلسلة الفلاتر: قص ← تحجيم ← (تركيب طبقة النص). نفس الأرقام اللي المعاينة حسبتها.
  static String _vf(CropBox b, String? overlayPath,
      {int? fps, bool whiteStroke = false, int? outW, int? outH}) {
    final ow = outW ?? Wa.stickerSize, oh = outH ?? Wa.stickerSize;
    // حشو شفاف لو المستطيل خارج الفيديو — بالمعادلات عشان يشتغل على أي مصدر.
    final pl = b.x < 0 ? -b.x : 0;
    final pt = b.y < 0 ? -b.y : 0;
    final pad = 'pad=iw+$pl+max(0\\,${b.x + b.w}-iw):ih+$pt+max(0\\,${b.y + b.h}-ih):$pl:$pt:color=#00000000@0,';
    final scale = whiteStroke && ow == Wa.stickerSize && oh == Wa.stickerSize
        // الحداية البيضا الموصى بيها في توثيق واتساب: ٨px حوالين الستيكر.
        ? 'scale=${Wa.stickerSize - 16}:${Wa.stickerSize - 16}:flags=lanczos,'
            'pad=${Wa.stickerSize}:${Wa.stickerSize}:8:8:color=white'
        : 'scale=$ow:$oh:flags=lanczos';
    final base = 'format=rgba,${pad}crop=${b.w}:${b.h}:${b.x + pl}:${b.y + pt},$scale,setsar=1';
    final tail = fps == null ? '' : ',fps=$fps';
    if (overlayPath == null) return '[0:v]$base$tail[v]';
    return '[0:v]$base[b];[1:v]scale=$ow:$oh[o];'
        '[b][o]overlay=0:0:format=auto$tail[v]';
  }

  /// أمر ستيكر ثابت من صورة — دالة نقيّة عشان تتختبر من غير ffmpeg.
  static String imageStickerCommand({
    required String input,
    required CropBox crop,
    required String outPath,
    String? overlayPath,
    bool whiteStroke = false,
    int q = 85,
  }) {
    final b = crop;
    return '-y -i "$input" ${overlayPath == null ? '' : '-i "$overlayPath" '}-frames:v 1 '
        '-filter_complex "${_vf(b, overlayPath, whiteStroke: whiteStroke)}" -map "[v]" '
        '-c:v libwebp -lossless 0 -q:v $q -compression_level 4 -map_metadata -1 "$outPath"';
  }

  /// ستيكر ثابت (صورة) — بنجرّب جودات لحد ما ينزل تحت ٥٠٠ ك.ب.
  static Future<String?> buildImageSticker({
    required String input,
    required CropBox crop,
    required String outPath,
    String? overlayPath,
    bool whiteStroke = false,
    void Function(String msg)? onLog,
  }) async {
    if (disabled) return null;
    for (final q in const [85, 70, 55, 40]) {
      final cmd = imageStickerCommand(
          input: input,
          crop: crop,
          outPath: outPath,
          overlayPath: overlayPath,
          whiteStroke: whiteStroke,
          q: q);
      final s = await FFmpegKit.execute(cmd);
      final rc = await s.getReturnCode();
      if (!ReturnCode.isSuccess(rc)) {
        onLog?.call('ترميز الصورة فشل');
        return null;
      }
      final f = File(outPath);
      if (!f.existsSync()) return null;
      if (f.lengthSync() <= Wa.stickerMaxBytes) return outPath;
      onLog?.call('الحجم ${(f.lengthSync() / 1024).round()} ك.ب — بنقلّل');
    }
    return null;
  }

  /// مصغّرات من الفيديو نفسه لشريط القص.
  static Future<List<String>> thumbnails(
      String input, String dirPath, int count, double seconds) async {
    if (disabled) return const [];
    final fps = seconds <= 0 ? 1.0 : (count / seconds);
    final pattern = '$dirPath/th_%02d.jpg';
    final cmd = '-y -i "$input" -vf "fps=${fps.toStringAsFixed(4)},scale=160:-2" '
        '-frames:v $count -q:v 5 "$pattern"';
    final s = await FFmpegKit.execute(cmd);
    final rc = await s.getReturnCode();
    if (!ReturnCode.isSuccess(rc)) return const [];
    final out = <String>[];
    for (var i = 1; i <= count; i++) {
      final f = File('$dirPath/th_${i.toString().padLeft(2, '0')}.jpg');
      if (f.existsSync()) out.add(f.path);
    }
    return out;
  }

  /// هل الفيديو فيه مسار صوت أصلًا؟
  static Future<bool> hasAudio(String path) async {
    if (disabled) return false;
    final s = await FFprobeKit.getMediaInformation(path);
    final info = s.getMediaInformation();
    if (info == null) return false;
    for (final st in info.getStreams()) {
      if (st.getType() == 'audio') return true;
    }
    return false;
  }

  /// إطار معاينة حقيقي من نفس أمر القص اللي بيتعمل للستيكر — عشان المعاينة تبقى ملف مش رسم.
  /// بيرجّع (المسار، الزمن بالمللي) عشان الشاشة تقرر تصغّر لو بطيء.
  static int? _activePreviewId;

  static Future<(String?, int)> previewFrame({
    required String input,
    required int atMs,
    required CropBox crop,
    required int srcWidth,
    required int srcHeight,
    required String outPath,
  }) async {
    if (disabled) return (null, 0);
    final prev = _activePreviewId;
    if (prev != null) {
      await FFmpegKit.cancel(prev); // ألغي الطلب القديم قبل الجديد
      _activePreviewId = null;
    }
    final b = crop;
    final at = (atMs / 1000).toStringAsFixed(3);
    final cmd = '-y -ss $at -i "$input" -frames:v 1 '
        '-filter_complex "${_vf(b, null)}" -map "[v]" "$outPath"';
    final sw = Stopwatch()..start();
    final session = await FFmpegKit.executeAsync(cmd);
    _activePreviewId = session.getSessionId();
    final rc = await session.getReturnCode();
    sw.stop();
    _activePreviewId = null;
    final ms = sw.elapsedMilliseconds;
    if (!ReturnCode.isSuccess(rc)) return (null, ms);
    final f = File(outPath);
    return (f.existsSync() ? outPath : null, ms);
  }

  /// خط عربي جوه التطبيق — بنطلّعه لملف مؤقت مرة واحدة عشان drawtext يلاقيه.
  static String? _fontPath;
  static Future<String?> stickerFontPath() async {
    if (disabled) return null;
    if (_fontPath != null && File(_fontPath!).existsSync()) return _fontPath;
    try {
      final tmp = await getTemporaryDirectory();
      final f = File('${tmp.path}/sticker_font_bold.ttf');
      if (!f.existsSync()) {
        final data = await rootBundle.load('assets/fonts/Cairo-Bold.ttf');
        await f.writeAsBytes(data.buffer.asUint8List(), flush: true);
      }
      _fontPath = f.path;
      return _fontPath;
    } catch (_) {
      return null;
    }
  }

  /// صوت مونو ٤٨ك بصيغة opus، وبعد loudnorm بنملأ أي فراغات في التوقيتات.
  static Future<String?> buildSound({
    required String input,
    required int startMs,
    required int durationMs,
    required String outPath,
    List<Range> exclude = const [],
    bool loop = false,
    void Function(String msg)? onLog,
  }) async {
    // بند ٤+٥: نفس فترات الفيديو، وملف صوت برّه بيتكرر لو أقصر من المقطع.
    final cmd = FfmpegCmd.sound(
        input: input,
        startMs: startMs,
        durationMs: durationMs,
        outPath: outPath,
        exclude: exclude,
        loop: loop);
    final s = await FFmpegKit.execute(cmd);
    final rc = await s.getReturnCode();
    if (!ReturnCode.isSuccess(rc)) {
      onLog?.call('توليد الصوت فشل');
      return null;
    }
    final f = File(outPath);
    if (!f.existsSync()) return null;
    if (f.lengthSync() > Wa.soundMaxBytes) {
      onLog?.call('الصوت أكبر من 256 ك.ب');
      return null;
    }
    return outPath;
  }

  /// سقف حجم الأصل قبل ما نحاول نضيف نص: لو الستيكر أصلًا قريب من حد واتساب
  /// مفيش مساحة معقولة للنص، فبنرفض بدل ما نطلّع ستيكر أتقل.
  static const textCopyMaxSourceBytes = 350 * 1024;

  /// أمر إضافة نص لستيكر موجود — دالة نقيّة عشان تتختبر من غير ffmpeg.
  static String addTextArgs(String webpIn, String overlayPath, String outPath) =>
      '-y -i "$webpIn" -loop 1 -i "$overlayPath" '
      '-filter_complex "[0:v][1:v]overlay=0:0" '
      '-c:v libwebp_anim -lossless 0 -q:v 75 -compression_level 4 -loop 0 -an "$outPath"';

  /// أسباب رفض نسخة النص — كل واحد ليه رسالة للمستخدم.
  static String? rejectionReason({
    required int sourceBytes,
    required bool encodeOk,
    required int? resultBytes,
    required bool timingSame,
  }) {
    if (sourceBytes > textCopyMaxSourceBytes) {
      return 'الستيكر ده كبير أصلاً (${(sourceBytes / 1024).round()} ك.ب) — مفيش مساحة للنص.';
    }
    if (!encodeOk || resultBytes == null) return 'مقدرتش أضيف النص على الستيكر.';
    if (resultBytes > Wa.stickerMaxBytes) {
      return 'النسخة بالنص طلعت ${(resultBytes / 1024).round()} ك.ب — أكبر من حد واتساب (٥٠٠ ك.ب).';
    }
    if (!timingSame) return 'النسخة بالنص غيّرت مدة الستيكر — مرفوضة.';
    return null; // مقبول
  }

  /// نسخة جديدة من ستيكر موجود عليها نص. الأصل مش بيتلمس، ومفيش تقليل جودة تلقائي:
  /// أي شرط مش متحقق ⇒ null والنسخة مش بتتحفظ.
  static Future<String?> addTextCopy({
    required String webpIn,
    required String overlayPath,
    required String outPath,
    void Function(String msg)? onLog,
  }) async {
    if (disabled) return null;
    final src = File(webpIn);
    if (!src.existsSync()) return null;
    final before = await probe(webpIn);

    final s = await FFmpegKit.execute(addTextArgs(webpIn, overlayPath, outPath));
    final rc = await s.getReturnCode();
    final out = File(outPath);
    final resultBytes = out.existsSync() ? out.lengthSync() : null;

    bool timingSame = true;
    if (ReturnCode.isSuccess(rc) && out.existsSync() && before != null) {
      final after = await probe(outPath);
      // نفس المدة بفارق إطار واحد مقبول.
      timingSame = after != null && (after.durationMs - before.durationMs).abs() <= 100;
    }

    final reason = rejectionReason(
      sourceBytes: src.lengthSync(),
      encodeOk: ReturnCode.isSuccess(rc),
      resultBytes: resultBytes,
      timingSame: timingSame,
    );
    if (reason != null) {
      onLog?.call(reason);
      if (out.existsSync()) out.deleteSync();
      return null;
    }
    return outPath;
  }

  /// أيقونة الحزمة ٩٦×٩٦ من أول ستيكر.
  static Future<String?> trayIcon(String stickerPath, String outPath) async {
    if (disabled) return null;
    final cmd = '-y -i "$stickerPath" -frames:v 1 -vf scale=${Wa.traySize}:${Wa.traySize} "$outPath"';
    final s = await FFmpegKit.execute(cmd);
    final rc = await s.getReturnCode();
    return ReturnCode.isSuccess(rc) ? outPath : null;
  }
}

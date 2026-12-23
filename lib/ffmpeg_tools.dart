import 'dart:io';

import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/return_code.dart';

import 'crop.dart';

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

  /// ستيكر متحرك ٥١٢×٥١٢ WebP، ونحاول نفضل تحت ٥٠٠ ك.ب بتقليل الجودة ثم الإطارات.
  static Future<String?> buildSticker({
    required String input,
    required int startMs,
    required int durationMs,
    required CropRect crop,
    required int srcWidth,
    required int srcHeight,
    required String outPath,
    void Function(String msg)? onLog,
  }) async {
    if (disabled) return null;
    final r = crop.toPixels(srcWidth, srcHeight);
    onLog?.call('قص ${r.w}x${r.h} من (${r.x},${r.y})');
    final secs = (durationMs / 1000).toStringAsFixed(3);
    final start = (startMs / 1000).toStringAsFixed(3);

    for (final attempt in const [
      [60, 15],
      [45, 15],
      [35, 12],
      [25, 10],
    ]) {
      final q = attempt[0], fps = attempt[1];
      onLog?.call('بنجرّب جودة $q و$fps إطار/ث');
      final cmd = '-y -ss $start -t $secs -i "$input" '
          '-vf "crop=${r.w}:${r.h}:${r.x}:${r.y},scale=${Wa.stickerSize}:${Wa.stickerSize}:flags=lanczos,setsar=1,fps=$fps" '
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
    required CropRect crop,
    required int srcWidth,
    required int srcHeight,
    required String outPath,
    int size = 512,
  }) async {
    if (disabled) return (null, 0);
    final prev = _activePreviewId;
    if (prev != null) {
      await FFmpegKit.cancel(prev); // ألغي الطلب القديم قبل الجديد
      _activePreviewId = null;
    }
    final r = crop.toPixels(srcWidth, srcHeight);
    final at = (atMs / 1000).toStringAsFixed(3);
    final cmd = '-y -ss $at -i "$input" -frames:v 1 '
        '-vf "crop=${r.w}:${r.h}:${r.x}:${r.y},scale=$size:$size:flags=lanczos,setsar=1" '
        '"$outPath"';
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

  /// صوت مونو ٤٨ك بصيغة opus، وبعد loudnorm بنملأ أي فراغات في التوقيتات.
  static Future<String?> buildSound({
    required String input,
    required int startMs,
    required int durationMs,
    required String outPath,
    void Function(String msg)? onLog,
  }) async {
    final secs = (durationMs / 1000).toStringAsFixed(3);
    final start = (startMs / 1000).toStringAsFixed(3);
    final cmd = '-y -ss $start -t $secs -i "$input" -vn '
        '-ac 1 -ar 48000 -c:a libopus -b:a 32k '
        '-af "loudnorm,aresample=48000:async=1:first_pts=0" '
        '-map_metadata -1 "$outPath"';
    final s = await FFmpegKit.execute(cmd);
    final rc = await s.getReturnCode();
    if (!ReturnCode.isSuccess(rc)) {
      onLog?.call('توليد الصوت فشل');
      return null;
    }
    final f = File(outPath);
    if (!f.existsSync()) return null;
    if (f.lengthSync() > Wa.soundMaxBytes) {
      onLog?.call('الصوت أكبر من ٢٥٦ ك.ب');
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

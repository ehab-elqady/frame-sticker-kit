import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'models.dart';

/// خطأ في حزمة جاية من بره — بالسبب اللي بيتقال للمستخدم.
class BundleError implements Exception {
  BundleError(this.reason);
  final String reason;
  @override
  String toString() => reason;
}

/// حزمة مشاركة = **ملف واحد** (zip) بيتفتح من شير شيت أندرويد، وفيه
/// `pack.json` + صور/أصوات الستيكرات. أي حزمة جاية من بره **بيانات غير موثوقة**،
/// فالفك بيتحقق من كل حاجة قبل ما يكتب أي بايت على الجهاز.
class PackBundle {
  PackBundle._();

  /// النوع اللي المانيفست بيعمل عليه intent filter، والامتداد اللي المستخدم بيشوفه.
  static const mimeType = 'application/x-laqta-pack';
  static const extension = '.laqta';

  static const formatVersion = 1;
  static const manifestName = 'pack.json';

  /// حدود الفك: ٦٠ ملف (٣٠ ستيكر × ٢ + بيانات + أيقونة) و٢ م.ب للملف و٤٠ م.ب للحزمة.
  static const maxFiles = 64;
  static const maxFileBytes = 2 * 1024 * 1024;
  static const maxTotalBytes = 40 * 1024 * 1024;

  /// الأنواع المسموحة بس — أي امتداد تاني بيترفض.
  static const allowedExtensions = {'.webp', '.opus', '.json'};

  /// اسم الحزمة لو الاسم موجود عند المستخدم: نسخة تانية باسم (٢) مش استبدال.
  static String uniqueName(String desired, Iterable<String> existing) {
    final base = desired.trim().isEmpty ? 'حزمة' : desired.trim();
    final taken = existing.toSet();
    if (!taken.contains(base)) return base;
    for (var i = 2; i < 1000; i++) {
      final candidate = '$base ($i)';
      if (!taken.contains(candidate)) return candidate;
    }
    return '$base (${DateTime.now().millisecondsSinceEpoch})';
  }

  /// بيكتب ملف الحزمة اللي بيتشارك.
  static File write(Pack pack, Directory packDir, String outPath) {
    final archive = Archive();
    final files = <String, List<int>>{};

    final stickers = <Map<String, dynamic>>[];
    for (final s in pack.stickers) {
      final img = File('${packDir.path}/${s.webp}');
      if (!img.existsSync()) continue;
      files[s.webp] = img.readAsBytesSync();
      if (s.opus != null) {
        final snd = File('${packDir.path}/${s.opus!}');
        if (snd.existsSync()) files[s.opus!] = snd.readAsBytesSync();
      }
      stickers.add(s.toJson());
    }
    final tray = File('${packDir.path}/tray.webp');
    if (tray.existsSync()) files['tray.webp'] = tray.readAsBytesSync();

    final manifest = <String, dynamic>{
      // رقم الإصدار من أول يوم: أي إصدار جاي بيقرا ملفات قديمة، والقارئ بيرفض
      // أي رقم أعلى من اللي بيفهمه برسالة واضحة بدل ما يطلع حزمة ناقصة.
      'format_version': formatVersion,
      'name': pack.name,
      'author': pack.author,
      'stickers': stickers,
    };
    archive.addFile(ArchiveFile.bytes(manifestName, utf8.encode(jsonEncode(manifest))));
    files.forEach((name, bytes) => archive.addFile(ArchiveFile.bytes(name, bytes)));

    final out = File(outPath);
    out.writeAsBytesSync(ZipEncoder().encode(archive));
    return out;
  }

  /// بيفك الحزمة بعد التحقق. أي حاجة مش مطابقة ⇒ [BundleError] ومفيش كتابة.
  static BundleContents read(String path) {
    final f = File(path);
    if (!f.existsSync()) throw BundleError('الملف مش موجود.');
    if (f.lengthSync() > maxTotalBytes) {
      throw BundleError('الملف أكبر من الحد المسموح (${maxTotalBytes ~/ (1024 * 1024)} م.ب).');
    }

    Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(f.readAsBytesSync());
    } catch (_) {
      throw BundleError('الملف مش حزمة لقطة صالحة.');
    }

    if (archive.files.length > maxFiles) {
      throw BundleError('الحزمة فيها ملفات أكتر من الحد (${archive.files.length}).');
    }

    var total = 0;
    final files = <String, Uint8List>{};
    for (final e in archive.files) {
      if (!e.isFile) continue;
      final name = e.name;
      _checkName(name);
      final bytes = Uint8List.fromList(e.content as List<int>);
      if (bytes.length > maxFileBytes) {
        throw BundleError('الملف «$name» أكبر من الحد المسموح.');
      }
      total += bytes.length;
      if (total > maxTotalBytes) {
        throw BundleError('الحزمة أكبر من الحد المسموح.');
      }
      files[name] = bytes;
    }

    final manifestBytes = files[manifestName];
    if (manifestBytes == null) throw BundleError('الحزمة مفيهاش بيانات ($manifestName).');

    Map<String, dynamic> manifest;
    try {
      manifest = jsonDecode(utf8.decode(manifestBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw BundleError('بيانات الحزمة مش مقروءة.');
    }
    final format = manifest['format_version'];
    if (format is! int) throw BundleError('الحزمة مفيهاش رقم إصدار.');
    if (format > formatVersion) {
      throw BundleError('الحزمة بنسخة أحدث ($format) من اللي التطبيق بيفهمه ($formatVersion).');
    }

    final rawStickers = manifest['stickers'];
    if (rawStickers is! List) throw BundleError('بيانات الستيكرات ناقصة.');

    final pack = Pack(
      id: '', // المستورد هو اللي بيحط المعرّف
      name: (manifest['name'] ?? 'حزمة').toString(),
      author: (manifest['author'] ?? 'لقطة').toString(),
    );
    for (final raw in rawStickers) {
      if (raw is! Map) throw BundleError('ستيكر في الحزمة مش مقروء.');
      final s = Sticker.fromJson(raw.cast<String, dynamic>());
      if (!files.containsKey(s.webp)) {
        throw BundleError('ستيكر في الحزمة ناقص صورته.');
      }
      if (s.opus != null && !files.containsKey(s.opus)) {
        throw BundleError('ستيكر في الحزمة ناقص صوته.');
      }
      pack.stickers.add(s);
    }
    if (pack.stickers.isEmpty) throw BundleError('الحزمة مفيهاش ستيكرات.');

    return BundleContents(pack: pack, files: files);
  }

  /// بيرفض المسارات الخطرة: `..` أو مسار مطلق أو امتداد غريب.
  static void _checkName(String name) {
    if (name.isEmpty) throw BundleError('اسم ملف فاضي في الحزمة.');
    if (name.startsWith('/') || name.startsWith('\\')) {
      throw BundleError('مسار مطلق في الحزمة اترفض.');
    }
    if (RegExp(r'^[A-Za-z]:').hasMatch(name)) {
      throw BundleError('مسار مطلق في الحزمة اترفض.');
    }
    final parts = name.split(RegExp(r'[/\\]'));
    if (parts.any((p) => p == '..' || p.isEmpty)) {
      throw BundleError('مسار فيه «..» في الحزمة اترفض.');
    }
    final dot = name.lastIndexOf('.');
    final ext = dot < 0 ? '' : name.substring(dot).toLowerCase();
    if (!allowedExtensions.contains(ext)) {
      throw BundleError('نوع ملف مش مسموح في الحزمة: $name');
    }
  }
}

/// نتيجة الفك: الحزمة + ملفاتها في الذاكرة.
class BundleContents {
  BundleContents({required this.pack, required this.files});
  final Pack pack;
  final Map<String, Uint8List> files;
}

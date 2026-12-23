import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'models.dart';
import 'pack_bundle.dart';
import 'store.dart';

/// مشاركة حزمة: بنجهّز ملف واحد ([PackBundle]) وبندرجه في شير شيت أندرويد.
/// الشير شيت نفسه بيعرض البلوتوث والواي فاي وNearby — مفيش بروتوكول نقل خاص بينا.
class PackShare {
  PackShare._();

  /// اسم ملف آمن من اسم الحزمة (عربي مسموح، وأي رمز غريب بيتشال).
  static String fileNameFor(String packName) {
    final clean = packName
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final base = clean.isEmpty ? 'حزمة' : clean;
    return '$base${PackBundle.extension}';
  }

  /// بيكتب الملف ويفتح الشير شيت. بيرجع مسار الملف، أو null لو فشل.
  static Future<String?> share(Pack pack) async {
    final tmp = await getTemporaryDirectory();
    final out = '${tmp.path}/${fileNameFor(pack.name)}';
    final file = PackBundle.write(pack, Store.i.packDir(pack), out);
    // النوع اللي بيتشارك بيه zip: بيعدّي على بلوتوث/Quick Share، والاستيراد عند
    // المستقبِل بيقرا الملف نفسه. النوع المخصص لسه مسجّل في المانيفست للمشاركة المباشرة.
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: 'application/zip')],
      title: 'مشاركة حزمة «${pack.name}»',
      text: 'حزمة «${pack.name}» من لقطة — افتحها بتطبيق لقطة عشان تضاف.',
    ));
    return file.path;
  }
}

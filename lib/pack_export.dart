import 'models.dart';

/// نتيجة تصدير أكتر من حزمة مرة واحدة.
class ExportOutcome {
  ExportOutcome();

  final List<String> added = [];

  /// الحزم اللي فشلت وسببها — عشان المستخدم ميتخمّنش.
  final List<({String name, String error})> failed = [];

  int get total => added.length + failed.length;
  bool get allOk => failed.isEmpty;
  bool get noneOk => added.isEmpty;

  /// رسالة واحدة تقول اللي حصل بالظبط: مين اتضاف ومين لأ وليه.
  String get message {
    if (total == 0) return 'مفيش حزم اتحددت.';
    if (allOk) return 'اتضافت ${added.length} حزمة لواتساب.';
    if (noneOk) {
      return 'مفيش حزمة اتضافت. جرّب تفتح واتساب وتضيفهم من هناك.';
    }
    final names = failed.map((f) => '«${f.name}»').join('، ');
    return 'اتضافت ${added.length} من $total. اللي فشلت: $names — جرّب تضيفها لوحدها.';
  }
}

/// تصدير الحزم واحدة ورا التانية — **إعلان واحد للمجموعة كلها**، والنتيجة
/// بتتقري حزمة حزمة عشان المستخدم يعرف أنهي واحدة نجحت.
class PackExport {
  PackExport._();

  static Future<ExportOutcome> exportMany(
    List<Pack> packs,
    Future<bool> Function(Pack pack) add, {
    void Function(Pack pack, int index, int total)? onProgress,
  }) async {
    final out = ExportOutcome();
    for (var i = 0; i < packs.length; i++) {
      final pack = packs[i];
      onProgress?.call(pack, i + 1, packs.length);
      try {
        final ok = await add(pack);
        if (ok) {
          out.added.add(pack.name);
        } else {
          out.failed.add((name: pack.name, error: 'واتساب مردّش'));
        }
      } catch (e) {
        out.failed.add((name: pack.name, error: '$e'));
      }
    }
    return out;
  }
}

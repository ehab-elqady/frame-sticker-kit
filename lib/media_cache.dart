import 'dart:io';

/// بند ١١: كاش الفيديو بمفتاح الرابط — عشان نفس الرابط مايتنزّلش كل مرة.
/// الحساب كله في دوال نقيّة (مفتاح الملف + خطة المسح) عشان يتست من غير جهاز.
class MediaCache {
  MediaCache._();
  static final MediaCache i = MediaCache._();

  /// أقصى حجم للكاش: ٢٠٠ م.ب.
  static const int maxBytes = 200 * 1024 * 1024;

  /// المسح التلقائي: أي ملف أقدم من ٧ أيام بيتشال.
  static const int maxAgeDays = 7;

  Directory? _dir;

  void init(Directory root) {
    final d = Directory('${root.path}/cache');
    if (!d.existsSync()) d.createSync(recursive: true);
    _dir = d;
  }

  Directory? get dir => _dir;

  /// مفتاح الملف من الرابط: FNV-1a مكتوب هنا بنفسه عشان يبقى ثابت
  /// بين التشغيلات (hashCode في Dart مش مضمون يفضل زي ما هو).
  /// 32-bit FNV-1a — يشتغل على الـVM وعلى الويب (أرقام JS مابتعديش 53 بت،
  /// فالماسك 64 بت كان بيفشل بناء الويب بالكامل).
  static String keyFor(String link) {
    var h = 0x811c9dc5;
    for (final b in link.trim().codeUnits) {
      h ^= b;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return h.toRadixString(16).padLeft(8, '0');
  }

  static String fileNameFor(String link, {String ext = '.mp4'}) =>
      '${keyFor(link)}$ext';

  /// خطة المسح: بترجّع أسماء الملفات اللي لازم تتشال.
  /// [olderThanDays] بيشيل القديم، وبعد كده [overMaxBytes] بيشيل الأقدم
  /// لحد ما الحجم يرجع تحت الحد.
  static List<String> planPurge(
    List<({String name, int bytes, DateTime modified})> files, {
    required DateTime now,
    int olderThanDays = maxAgeDays,
    int overMaxBytes = maxBytes,
  }) {
    final out = <String>[];
    final kept = <({String name, int bytes, DateTime modified})>[];
    for (final f in files) {
      if (now.difference(f.modified).inDays >= olderThanDays) {
        out.add(f.name);
      } else {
        kept.add(f);
      }
    }
    var total = kept.fold<int>(0, (s, f) => s + f.bytes);
    kept.sort((a, b) => a.modified.compareTo(b.modified)); // الأقدم الأول
    for (final f in kept) {
      if (total <= overMaxBytes) break;
      out.add(f.name);
      total -= f.bytes;
    }
    return out;
  }

  File? lookup(String link) {
    final d = _dir;
    if (d == null) return null;
    for (final ext in const ['.mp4', '.webm', '.mov', '.mkv', '.jpg', '.png']) {
      final f = File('${d.path}/${fileNameFor(link, ext: ext)}');
      if (f.existsSync() && f.lengthSync() > 0) return f;
    }
    return null;
  }

  Future<File?> put(String link, File src) async {
    final d = _dir;
    if (d == null || !src.existsSync()) return null;
    final ext = src.path.contains('.') ? '.${src.path.split('.').last}' : '.mp4';
    final dst = File('${d.path}/${fileNameFor(link, ext: ext)}');
    await src.copy(dst.path);
    return dst;
  }

  List<({String name, int bytes, DateTime modified})> listing() {
    final d = _dir;
    if (d == null) return const [];
    return d
        .listSync()
        .whereType<File>()
        .map((f) => (name: f.path.split('/').last, bytes: f.lengthSync(), modified: f.lastModifiedSync()))
        .toList();
  }

  int get sizeBytes => listing().fold(0, (s, f) => s + f.bytes);

  /// المسح التلقائي (٧ أيام + الحد الأقصى). بيرجّع عدد الملفات اللي اتشالت.
  int purge({DateTime? now}) {
    final d = _dir;
    if (d == null) return 0;
    final names = planPurge(listing(), now: now ?? DateTime.now());
    var n = 0;
    for (final name in names) {
      final f = File('${d.path}/$name');
      if (f.existsSync()) {
        f.deleteSync();
        n++;
      }
    }
    return n;
  }

  /// «امسح الكاش» — بيمسح كل حاجة.
  int clear() {
    final d = _dir;
    if (d == null) return 0;
    var n = 0;
    for (final f in d.listSync().whereType<File>()) {
      f.deleteSync();
      n++;
    }
    return n;
  }
}

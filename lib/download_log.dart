import 'dart:convert';
import 'dart:io';

import 'error_log.dart';

/// حالة محاولة تنزيل.
enum DownloadStatus {
  /// لسه شغالة.
  running,

  /// نزّلت وفتحت في المحرر.
  complete,

  /// فشلت — والسبب في [DownloadEntry.reason].
  failed,

  /// اتقطعت (المستخدم قفل الشاشة أو التنزيل وقف قبل ما يخلص).
  stopped,
}

String downloadStatusLabel(DownloadStatus s) => switch (s) {
      DownloadStatus.running => 'شغّال',
      DownloadStatus.complete => 'مكتمل',
      DownloadStatus.failed => 'فاشل',
      DownloadStatus.stopped => 'متوقف',
    };

/// محاولة تنزيل واحدة. كل محاولة بتتسجل — ناجحة أو فاشلة أو متوقفة.
class DownloadEntry {
  DownloadEntry({
    required this.id,
    required this.source,
    required this.startedAt,
    this.endedAt,
    this.status = DownloadStatus.running,
    this.reason = '',
    this.path = '',
  });

  final String id;

  /// الرابط اللي المستخدم حطه.
  final String source;
  final int startedAt;
  int? endedAt;
  DownloadStatus status;
  String reason;

  /// مسار الفيديو المنزّل على الجهاز (بند ١١: جلب سريع من الكاش).
  /// فاضي = مش معروف (سطر قديم) أو التحميل مكملش.
  String path;

  Map<String, dynamic> toJson() => {
        'id': id,
        'source': source,
        'startedAt': startedAt,
        'endedAt': endedAt,
        'status': status.name,
        'reason': reason,
        'path': path,
      };

  factory DownloadEntry.fromJson(Map<String, dynamic> j) => DownloadEntry(
        id: (j['id'] ?? '').toString(),
        source: (j['source'] ?? '').toString(),
        startedAt: (j['startedAt'] as num?)?.toInt() ?? 0,
        endedAt: (j['endedAt'] as num?)?.toInt(),
        // حالة غير معروفة (ملف من نسخة أقدم/أحدث): بنقراها كـ«متوقف» بدل ما نرمي السطر.
        status: DownloadStatus.values.firstWhere(
          (s) => s.name == j['status'],
          orElse: () => DownloadStatus.stopped,
        ),
        reason: (j['reason'] ?? '').toString(),
        // سطر قديم من غير مسار: بيتقرا فاضي، مش crash.
        path: (j['path'] ?? '').toString(),
      );
}

/// سجل التحميلات: ملف جديد (`downloads.json`) جنب `packs.json`.
/// `packs.json` نفسه مش بيتلمس — مفيش ترحيل ومفيش مسح لأي بيانات قديمة.
class DownloadLog {
  DownloadLog._();
  static final DownloadLog i = DownloadLog._();

  final List<DownloadEntry> entries = [];
  File? _file;
  bool _ready = false;
  int _seq = 0;

  bool get onDisk => _file != null;

  /// للاختبارات بس: بترجّع الحالة الأولية عشان الملف يتقرا تاني.
  void resetForTests() {
    _ready = false;
    _file = null;
  }

  Future<void> init(Directory root) async {
    if (_ready) return;
    final f = File('${root.path}/downloads.json');
    _file = f;
    if (f.existsSync()) {
      try {
        final raw = jsonDecode(f.readAsStringSync());
        final list = raw is Map<String, dynamic> ? raw['entries'] : raw;
        if (list is List) {
          entries
            ..clear()
            ..addAll(list
                .whereType<Map>()
                .map((e) => DownloadEntry.fromJson(e.cast<String, dynamic>())));
        }
      } catch (e, st) {
        // ملف تالف: بنحتفظ بيه نسخة جنبه بدل ما نمسحه، ونكمّل بسجل فاضي.
        ErrorLog.record(e, st, where: 'DownloadLog.init');
        try {
          f.copySync('${f.path}.broken-${DateTime.now().millisecondsSinceEpoch}');
        } catch (_) {}
      }
    }
    _ready = true;
  }

  /// بداية محاولة. بترجع المعرّف اللي بنقفل بيه المحاولة.
  String start(String source, {DateTime? at}) {
    final now = at ?? DateTime.now();
    final id = 'dl-${now.millisecondsSinceEpoch}-${_seq++}';
    entries.insert(
      0,
      DownloadEntry(id: id, source: source.trim(), startedAt: now.millisecondsSinceEpoch),
    );
    _save();
    return id;
  }

  void finish(String id, DownloadStatus status,
      {String reason = '', DateTime? at, String path = ''}) {
    final e = byId(id);
    if (e == null) return;
    if (path.isNotEmpty) e.path = path;
    e.status = status;
    e.reason = reason;
    e.endedAt = (at ?? DateTime.now()).millisecondsSinceEpoch;
    _save();
  }

  DownloadEntry? byId(String id) {
    for (final e in entries) {
      if (e.id == id) return e;
    }
    return null;
  }

  List<DownloadEntry> filtered(DownloadStatus? status) =>
      status == null ? List.unmodifiable(entries) : entries.where((e) => e.status == status).toList();

  int countOf(DownloadStatus s) => entries.where((e) => e.status == s).length;

  void deleteIds(Iterable<String> ids) {
    final set = ids.toSet();
    entries.removeWhere((e) => set.contains(e.id));
    _save();
  }

  void clear() {
    entries.clear();
    _save();
  }

  void _save() {
    final f = _file;
    if (f == null) return;
    try {
      f.writeAsStringSync(jsonEncode({
        'entries': entries.map((e) => e.toJson()).toList(),
      }));
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'DownloadLog.save');
    }
  }
}

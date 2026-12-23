import 'dart:convert';

class Sticker {
  Sticker({
    required this.id,
    required this.webp,
    this.opus,
    this.emojis = const ['😀'],
    this.durationMs = 0,
    this.pinned = false,
    this.description = '',
    this.rights = '',
  });

  final String id;
  String webp;
  String? opus;
  /// لحد ٣ إيموجي — واتساب بيستخدمها للبحث، وبتتبعت للـprovider مفصولة بفاصلة.
  List<String> emojis;

  String get emojiCsv => emojis.take(3).join(',');
  int durationMs;

  /// مثبّت في أول قائمة الملصقات. عرض محلي بس: مش بيغيّر ترتيب التصدير
  /// لواتساب ولا بيزوّد إصدار الحزمة (2026-12-23).
  bool pinned;

  /// الوصف والحقوق اللي اتحفظوا مع الستيكر وقت إنشائه (2026-12-23).
  /// ستيكرات قديمة مفيهاش المفتاحين: بتتقرا فاضية وبتفضل زي ما هي.
  String description;
  String rights;

  Map<String, dynamic> toJson() => {
        'id': id,
        'webp': webp,
        'opus': opus,
        'emoji': emojiCsv,
        'emojis': emojis.take(3).toList(),
        'durationMs': durationMs,
        'pinned': pinned,
        'description': description,
        'rights': rights,
      };

  factory Sticker.fromJson(Map<String, dynamic> j) => Sticker(
        id: j['id'] as String,
        webp: j['webp'] as String,
        opus: j['opus'] as String?,
        emojis: (j['emojis'] as List?)?.map((e) => e.toString()).toList() ??
            ((j['emoji'] as String?)?.split(',') ?? const ['😀']),
        durationMs: (j['durationMs'] as int?) ?? 0,
        // ملفات قديمة مفيهاش المفتاح: بتتقرا كـ«مش مثبّت» ومش بنرميها.
        pinned: (j['pinned'] as bool?) ?? false,
        description: (j['description'] as String?) ?? '',
        rights: (j['rights'] as String?) ?? '',
      );
}

/// الحزمة: الهوية = authority + المعرّف الثابت، والاسم العربي مجرد عرض.
class Pack {
  Pack({
    required this.id,
    required this.name,
    this.author = 'لقطة',
    this.imageDataVersion = 1,
    this.createdAt = 0,
    this.updatedAt = 0,
    this.pinned = false,
    List<Sticker>? stickers,
  }) : stickers = stickers ?? <Sticker>[];

  final String id;
  String name;
  String author;
  int imageDataVersion;
  int createdAt;
  int updatedAt;

  /// مثبّت في أول قائمة الحزم — عرض محلي بس.
  bool pinned;
  final List<Sticker> stickers;

  int get count => stickers.length;
  bool get canExport => count >= 3 && count <= 30;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'author': author,
        'imageDataVersion': imageDataVersion,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'pinned': pinned,
        'stickers': stickers.map((s) => s.toJson()).toList(),
      };

  factory Pack.fromJson(Map<String, dynamic> j) => Pack(
        id: j['id'] as String,
        name: j['name'] as String,
        author: (j['author'] as String?) ?? 'لقطة',
        imageDataVersion: (j['imageDataVersion'] as int?) ?? 1,
        createdAt: (j['createdAt'] as int?) ?? 0,
        updatedAt: (j['updatedAt'] as int?) ?? 0,
        pinned: (j['pinned'] as bool?) ?? false,
        stickers: ((j['stickers'] as List?) ?? const [])
            .map((e) => Sticker.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  String encode() => jsonEncode(toJson());
}

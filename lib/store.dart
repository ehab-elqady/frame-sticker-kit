import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';

import 'models.dart';
import 'pack_bundle.dart';

/// تخزين محلي بسيط: ملف JSON + ملفات الستيكرات جنبه.
class Store {
  Store._();
  static final Store i = Store._();

  final List<Pack> packs = [];
  late Directory root;
  bool _ready = false;

  /// للتستات: مسار بديل بدل مجلد التطبيق.
  String? rootOverride;

  /// على الويب مفيش ملفات — بنشتغل في الذاكرة بس (الويب للمعاينة والتصميم).
  bool get onWeb => kIsWeb;

  /// للاختبارات: بتخلي [init] يقرا من جديد (بعد ما المسار يتغيّر).
  void resetForTests() {
    _ready = false;
    packs.clear();
  }

  Future<void> init() async {
    if (_ready) return;
    if (kIsWeb) {
      _ready = true; // مفيش قرص على الويب
      return;
    }
    final docs = rootOverride == null
        ? await getApplicationDocumentsDirectory()
        : Directory(rootOverride!);
    root = Directory('${docs.path}/laqta');
    if (!root.existsSync()) root.createSync(recursive: true);
    if (!root.existsSync()) root.createSync(recursive: true);
    final f = File('${root.path}/packs.json');
    if (f.existsSync()) {
      try {
        final list = jsonDecode(f.readAsStringSync()) as List;
        packs
          ..clear()
          ..addAll(list.map((e) => Pack.fromJson(e as Map<String, dynamic>)));
      } catch (_) {
        // ملف تالف: نبدأ فاضي بدل ما التطبيق يقع.
      }
    }
    _ready = true;
  }

  Future<void> save() async {
    if (kIsWeb) return;
    final f = File('${root.path}/packs.json');
    await f.writeAsString(jsonEncode(packs.map((p) => p.toJson()).toList()));
  }

  Directory packDir(Pack p) {
    if (kIsWeb) return Directory('');
    final d = Directory('${root.path}/${p.id}');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  File stickerFile(Pack p, Sticker s) => File('${packDir(p).path}/${s.webp}');
  File? soundFile(Pack p, Sticker s) =>
      s.opus == null ? null : File('${packDir(p).path}/${s.opus!}');

  Pack? byId(String id) {
    for (final p in packs) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// معرّف ASCII ثابت ومستقل عن الاسم العربي.
  String newPackId() {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final r = Random.secure();
    return List.generate(16, (_) => chars[r.nextInt(chars.length)]).join();
  }

  String newStickerId() {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final r = Random.secure();
    return List.generate(12, (_) => chars[r.nextInt(chars.length)]).join();
  }

  Future<Pack> createPack(String name) async {
    final p = Pack(
      id: newPackId(),
      name: name,
      createdAt: DateTime.now().millisecondsSinceEpoch,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    packs.add(p);
    await save();
    return p;
  }

  /// استيراد حزمة جاية من بره (ملف `.laqta`).
  /// الفك بيتحقق من كل حاجة الأول ([PackBundle.read])؛ مفيش أي كتابة قبل ما الملف يعدّي.
  /// الاسم المتعارض بيبقى نسخة تانية «(٢)» — مفيش استبدال لحزمة موجودة.
  Future<Pack> importBundle(String path) async {
    final contents = PackBundle.read(path);
    final name = PackBundle.uniqueName(contents.pack.name, packs.map((p) => p.name));
    final pack = await createPack(name);
    final dir = packDir(pack);
    for (final s in contents.pack.stickers) {
      final img = contents.files[s.webp];
      if (img == null) continue;
      File('${dir.path}/${s.webp}').writeAsBytesSync(img);
      if (s.opus != null) {
        final snd = contents.files[s.opus!];
        if (snd != null) File('${dir.path}/${s.opus!}').writeAsBytesSync(snd);
      }
      pack.stickers.add(s);
    }
    final tray = contents.files['tray.webp'];
    if (tray != null) File('${dir.path}/tray.webp').writeAsBytesSync(tray);
    await bumpVersion(pack);
    return pack;
  }

  Future<void> touch(Pack p) async {
    p.updatedAt = DateTime.now().millisecondsSinceEpoch;
    await save();
  }

  /// أي تعديل على محتوى حزمة منشورة لازم يزوّد الإصدار عشان واتساب يعرف إن المحتوى اتغيّر.
  /// نسخة من الستيكر من غير صوت: ملف جديد بنفس الصورة، وكل حاجة تانية زي ما هي.
  /// بترجع الستيكر الجديد، أو null لو ملف الصورة مش موجود.
  Future<Sticker?> copyStickerWithoutSound(Pack p, Sticker s) async {
    final src = stickerFile(p, s);
    if (!src.existsSync()) return null;
    final dir = packDir(p);
    final id = newStickerId();
    src.copySync('${dir.path}/$id.webp');
    final copy = Sticker(
      id: id,
      webp: '$id.webp',
      opus: null,
      emojis: List<String>.from(s.emojis),
      durationMs: s.durationMs,
      description: s.description,
      rights: s.rights,
    );
    p.stickers.add(copy);
    await bumpVersion(p);
    return copy;
  }

  /// نسخة جديدة من ستيكر موجود بصورتها الجديدة (بعد ما النص يترسم عليها).
  /// الأصل **ما بيتلمسش**: النسخة بتاخد معرّف جديد وملف جديد، والصوت بيتنسخ معاها.
  Future<Sticker?> copyStickerWithImage(Pack p, Sticker s, String newWebpPath) async {
    final src = File(newWebpPath);
    if (!src.existsSync()) return null;
    final dir = packDir(p);
    final id = newStickerId();
    src.copySync('${dir.path}/$id.webp');
    String? opus;
    final oldSound = soundFile(p, s);
    if (oldSound != null && oldSound.existsSync()) {
      oldSound.copySync('${dir.path}/$id.opus');
      opus = '$id.opus';
    }
    final copy = Sticker(
      id: id,
      webp: '$id.webp',
      opus: opus,
      emojis: List<String>.from(s.emojis),
      durationMs: s.durationMs,
      description: s.description,
      rights: s.rights,
    );
    p.stickers.add(copy);
    await bumpVersion(p);
    return copy;
  }

  /// بند ٦: «أكتب على القديم» — بيستبدل ملفات ستيكر موجود بنفس الـid،
  /// من غير ما يزوّد ستيكر جديد في الحزمة.
  Future<bool> replaceStickerFiles(
    Pack p,
    Sticker s, {
    required String webpPath,
    String? opusPath,
    required int durationMs,
  }) async {
    final w = File(webpPath);
    if (!w.existsSync()) return false;
    final dir = packDir(p);
    w.copySync('${dir.path}/${s.id}.webp');
    final oldSound = File('${dir.path}/${s.id}.opus');
    if (opusPath != null && File(opusPath).existsSync()) {
      File(opusPath).copySync(oldSound.path);
      s.opus = '${s.id}.opus';
    } else {
      if (oldSound.existsSync()) oldSound.deleteSync();
      s.opus = null;
    }
    s.durationMs = durationMs;
    await bumpVersion(p);
    return true;
  }

  /// بيحط صوت جاهز (opus) على ستيكر موجود. بيرجع false لو الملف مش موجود.
  Future<bool> setStickerSound(Pack p, Sticker s, String opusPath) async {
    final src = File(opusPath);
    if (!src.existsSync()) return false;
    final dir = packDir(p);
    final name = '${s.id}.opus';
    src.copySync('${dir.path}/$name');
    s.opus = name;
    await bumpVersion(p);
    return true;
  }

  Future<void> bumpVersion(Pack p) async {
    p.imageDataVersion += 1;
    await touch(p);
  }

  /// المثبّت الأول، وباقي العناصر بترتيب المستخدم زي ما هو — التثبيت بيقدّم بس.
  List<Pack> get packsOrdered => [
        ...packs.where((p) => p.pinned),
        ...packs.where((p) => !p.pinned),
      ];

  List<Sticker> stickersOrdered(Pack p) => [
        ...p.stickers.where((s) => s.pinned),
        ...p.stickers.where((s) => !s.pinned),
      ];

  Future<void> setPackPinned(Pack p, bool v) async {
    p.pinned = v;
    await save(); // مش bumpVersion: التثبيت عرض محلي ومش بيغيّر محتوى الحزمة
  }

  Future<void> setStickerPinned(Pack pack, Sticker s, bool v) async {
    s.pinned = v;
    await save();
  }

  Future<void> deletePack(Pack p) async {
    packs.remove(p);
    final d = Directory('${root.path}/${p.id}');
    if (d.existsSync()) d.deleteSync(recursive: true);
    await save();
  }
}

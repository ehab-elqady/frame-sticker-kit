import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/models.dart';
import 'package:laqta/store.dart';

/// تعديل ستيكر موجود — الجزء اللي مش محتاج ffmpeg: نسخة بدون صوت، وتركيب صوت جاهز.
void main() {
  late Directory tmp;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('laqta_edit');
    Store.i.rootOverride = tmp.path;
    Store.i.resetForTests();
    await Store.i.init();
  });

  tearDown(() {
    Store.i.rootOverride = null;
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<(Pack, Sticker)> makePack() async {
    final p = await Store.i.createPack('حزمة');
    final dir = Store.i.packDir(p);
    final id = Store.i.newStickerId();
    File('${dir.path}/$id.webp').writeAsBytesSync(List.filled(32, 7));
    File('${dir.path}/$id.opus').writeAsBytesSync(List.filled(16, 3));
    final s = Sticker(
      id: id,
      webp: '$id.webp',
      opus: '$id.opus',
      emojis: const ['😀', '🔥'],
      durationMs: 2400,
      description: 'ستيكر من فيديو',
      rights: 'الفيديو مش ملكي',
    );
    p.stickers.add(s);
    await Store.i.save();
    return (p, s);
  }

  test('نسخة بدون صوت: ملف جديد، نفس البيانات، والأصل زي ما هو', () async {
    final (p, s) = await makePack();
    final before = p.imageDataVersion;

    final copy = await Store.i.copyStickerWithoutSound(p, s);
    expect(copy, isNotNull);
    expect(copy!.id, isNot(s.id), reason: 'معرّف جديد');
    expect(copy.opus, isNull, reason: 'من غير صوت');
    expect(copy.durationMs, 2400);
    expect(copy.emojis, s.emojis);
    expect(copy.description, 'ستيكر من فيديو');
    expect(copy.rights, 'الفيديو مش ملكي');
    expect(File('${Store.i.packDir(p).path}/${copy.webp}').existsSync(), isTrue);
    expect(p.stickers.length, 2);
    expect(s.opus, '${s.id}.opus', reason: 'الأصل زي ما هو');
    expect(p.imageDataVersion, before + 1, reason: 'واتساب لازم يعرف إن فيه جديد');
  });

  test('نسخة بدون صوت: ملف الصورة ناقص ⇒ مفيش نسخة ومفيش إصدار جديد', () async {
    final (p, s) = await makePack();
    File('${Store.i.packDir(p).path}/${s.webp}').deleteSync();
    final before = p.imageDataVersion;
    final copy = await Store.i.copyStickerWithoutSound(p, s);
    expect(copy, isNull);
    expect(p.stickers.length, 1);
    expect(p.imageDataVersion, before);
  });

  test('تغيير الصوت: الصوت بيتنسخ جوه الحزمة والستيكر بيشاور عليه', () async {
    final (p, s) = await makePack();
    final src = File('${tmp.path}/new.opus')..writeAsBytesSync(List.filled(20, 9));
    final before = p.imageDataVersion;

    final ok = await Store.i.setStickerSound(p, s, src.path);
    expect(ok, isTrue);
    expect(s.opus, '${s.id}.opus');
    final saved = File('${Store.i.packDir(p).path}/${s.id}.opus');
    expect(saved.existsSync(), isTrue);
    expect(saved.readAsBytesSync().length, 20, reason: 'الصوت الجديد هو اللي اتحفظ');
    expect(p.imageDataVersion, before + 1);
  });

  test('تغيير الصوت: ملف مش موجود ⇒ false والستيكر زي ما هو', () async {
    final (p, s) = await makePack();
    final before = p.imageDataVersion;
    final ok = await Store.i.setStickerSound(p, s, '${tmp.path}/missing.opus');
    expect(ok, isFalse);
    expect(p.imageDataVersion, before);
  });


  test('نسخة بصورة جديدة (النص): الأصل ما بيتلمسش والصوت بيتنسخ', () async {
    final (p, s) = await makePack();
    final before = p.imageDataVersion;
    final newImg = File('${tmp.path}/with_text.webp')
      ..writeAsBytesSync(List.filled(48, 5));

    final copy = await Store.i.copyStickerWithImage(p, s, newImg.path);
    expect(copy, isNotNull);
    expect(copy!.id, isNot(s.id));
    expect(copy.opus, '${copy.id}.opus', reason: 'الصوت اتنقل للنسخة');
    expect(copy.durationMs, 2400);
    expect(copy.emojis, s.emojis);
    expect(copy.description, 'ستيكر من فيديو');
    expect(p.stickers.length, 2);
    expect(p.imageDataVersion, before + 1);

    final dir = Store.i.packDir(p);
    // النسخة فيها الصورة الجديدة، والأصل زي ما هو.
    expect(File('${dir.path}/${copy.webp}').readAsBytesSync().first, 5);
    expect(File('${dir.path}/${s.webp}').readAsBytesSync().first, 7);
    expect(File('${dir.path}/${copy.id}.opus').existsSync(), isTrue);
  });

  test('نسخة بصورة جديدة: الصورة مش موجودة ⇒ مفيش نسخة', () async {
    final (p, s) = await makePack();
    final before = p.imageDataVersion;
    final copy = await Store.i.copyStickerWithImage(p, s, '${tmp.path}/missing.webp');
    expect(copy, isNull);
    expect(p.stickers.length, 1);
    expect(p.imageDataVersion, before);
  });
}

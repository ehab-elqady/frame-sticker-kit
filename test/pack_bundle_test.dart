import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/models.dart';
import 'package:laqta/pack_bundle.dart';
import 'package:laqta/pack_share.dart';
import 'package:laqta/store.dart';

/// بند ٥ — ١/٣: صيغة ملف الحزمة اللي بتتشارك.
/// الأمان هنا أهم من الخاصية: كل حزمة جاية من بره بيانات غير موثوقة.
void main() {
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('laqta_bundle');
  });

  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  Pack makePack() {
    final dir = Directory('${tmp.path}/pack')..createSync(recursive: true);
    File('${dir.path}/a.webp').writeAsBytesSync(List.filled(40, 1));
    File('${dir.path}/a.opus').writeAsBytesSync(List.filled(20, 2));
    File('${dir.path}/b.webp').writeAsBytesSync(List.filled(30, 3));
    final p = Pack(id: 'p1', name: 'حزمتي', stickers: [
      Sticker(
        id: 'a',
        webp: 'a.webp',
        opus: 'a.opus',
        emojis: ['😀', '🔥'],
        durationMs: 2000,
        description: 'وصف',
        rights: 'حقوق',
      ),
      Sticker(id: 'b', webp: 'b.webp', durationMs: 1500),
    ]);
    return p;
  }

  Directory packDir() => Directory('${tmp.path}/pack');

  test('الكتابة والقراءة: نفس الحزمة بنفس البيانات', () {
    final p = makePack();
    final out = PackBundle.write(p, packDir(), '${tmp.path}/out.laqta');
    expect(out.existsSync(), isTrue);

    final back = PackBundle.read(out.path);
    expect(back.pack.name, 'حزمتي');
    expect(back.pack.stickers.length, 2);
    expect(back.pack.stickers.first.emojis, ['😀', '🔥']);
    expect(back.pack.stickers.first.durationMs, 2000);
    expect(back.pack.stickers.first.description, 'وصف');
    expect(back.pack.stickers.first.rights, 'حقوق');
    expect(back.pack.stickers[1].opus, isNull);
    expect(back.files.keys, containsAll(['pack.json', 'a.webp', 'a.opus', 'b.webp']));
  });

  test('ملف البيانات فيه رقم إصدار واسم الحزمة الأصلي', () {
    final p = makePack();
    final out = PackBundle.write(p, packDir(), '${tmp.path}/out.laqta');
    final archive = ZipDecoder().decodeBytes(out.readAsBytesSync());
    final manifest = jsonDecode(
      utf8.decode(archive.files.firstWhere((f) => f.name == 'pack.json').content as List<int>),
    ) as Map<String, dynamic>;
    expect(manifest['format_version'], 1);
    expect(manifest['name'], 'حزمتي');
    // اسم الملف المضغوط مش مصدر الاسم.
    expect(out.path.endsWith('out.laqta'), isTrue);
  });

  File buildZip(String name, Map<String, List<int>> files) {
    final a = Archive();
    files.forEach((n, b) => a.addFile(ArchiveFile.bytes(n, b)));
    final f = File('${tmp.path}/$name')..writeAsBytesSync(ZipEncoder().encode(a));
    return f;
  }

  Map<String, List<int>> goodManifest({int version = 1}) => {
        'pack.json': utf8.encode(jsonEncode({
          'format_version': version,
          'name': 'حزمة',
          'stickers': [
            {'id': 'a', 'webp': 'a.webp', 'opus': null, 'emojis': ['😀'], 'durationMs': 1000},
          ],
        })),
        'a.webp': List.filled(10, 1),
      };

  test('إصدار أعلى من اللي التطبيق بيفهمه بيترفض برسالة واضحة', () {
    final f = buildZip('v2.laqta', goodManifest(version: 2));
    expect(
      () => PackBundle.read(f.path),
      throwsA(isA<BundleError>().having((e) => e.reason, 'reason', contains('أحدث'))),
    );
  });

  test('مسارات بتطلع بره (../) بترفض', () {
    final files = goodManifest();
    files['../evil.webp'] = List.filled(10, 1);
    final f = buildZip('traversal.laqta', files);
    expect(
      () => PackBundle.read(f.path),
      throwsA(isA<BundleError>().having((e) => e.reason, 'reason', contains('..'))),
    );
  });

  test('مسار مطلق بترفض', () {
    final files = goodManifest();
    files['/etc/passwd.webp'] = List.filled(10, 1);
    final f = buildZip('absolute.laqta', files);
    expect(() => PackBundle.read(f.path), throwsA(isA<BundleError>()));
  });

  test('نوع ملف غريب بترفض', () {
    final files = goodManifest();
    files['run.sh'] = List.filled(10, 1);
    final f = buildZip('weird.laqta', files);
    expect(
      () => PackBundle.read(f.path),
      throwsA(isA<BundleError>().having((e) => e.reason, 'reason', contains('مش مسموح'))),
    );
  });

  test('عدد ملفات أكتر من الحد بترفض', () {
    final files = goodManifest();
    for (var i = 0; i < PackBundle.maxFiles; i++) {
      files['x$i.webp'] = List.filled(4, 1);
    }
    final f = buildZip('many.laqta', files);
    expect(
      () => PackBundle.read(f.path),
      throwsA(isA<BundleError>().having((e) => e.reason, 'reason', contains('أكتر من الحد'))),
    );
  });

  test('ملف أكبر من الحد بترفض', () {
    final files = goodManifest();
    files['big.webp'] = List.filled(PackBundle.maxFileBytes + 1, 1);
    final f = buildZip('big.laqta', files);
    expect(
      () => PackBundle.read(f.path),
      throwsA(isA<BundleError>().having((e) => e.reason, 'reason', contains('أكبر من الحد'))),
    );
  });

  test('من غير ملف بيانات بترفض', () {
    final f = buildZip('nomanifest.laqta', {'a.webp': List.filled(10, 1)});
    expect(() => PackBundle.read(f.path), throwsA(isA<BundleError>()));
  });

  test('ستيكر بيشاور على صورة مش موجودة بترفض', () {
    final files = goodManifest();
    files.remove('a.webp');
    files['other.webp'] = List.filled(10, 1);
    final f = buildZip('missing.laqta', files);
    expect(
      () => PackBundle.read(f.path),
      throwsA(isA<BundleError>().having((e) => e.reason, 'reason', contains('ناقص'))),
    );
  });

  test('ملف مش zip خالص بيترفض', () {
    final f = File('${tmp.path}/notzip.laqta')..writeAsStringSync('مرحبا');
    expect(() => PackBundle.read(f.path), throwsA(isA<BundleError>()));
  });

  test('نفس الاسم عند المستخدم ⇒ نسخة تانية (٢) مش استبدال', () {
    expect(PackBundle.uniqueName('حزمتي', []), 'حزمتي');
    expect(PackBundle.uniqueName('حزمتي', ['حزمتي']), 'حزمتي (2)');
    expect(PackBundle.uniqueName('حزمتي', ['حزمتي', 'حزمتي (2)']), 'حزمتي (3)');
    expect(PackBundle.uniqueName('  ', []), 'حزمة');
  });

  test('اسم ملف المشاركة آمن ومفهوم', () {
    expect(PackShare.fileNameFor('حزمتي'), 'حزمتي.laqta');
    expect(PackShare.fileNameFor('a/b:c*?'), 'a b c.laqta');
    expect(PackShare.fileNameFor('   '), 'حزمة.laqta');
    expect(PackShare.fileNameFor('حزمة\nجديدة'), 'حزمة جديدة.laqta');
  });

  group('الاستيراد في المتجر', () {
    setUp(() async {
      Store.i.rootOverride = '${tmp.path}/store';
      Store.i.resetForTests();
      await Store.i.init();
    });

    test('حزمة واردة بتتحول حزمة جديدة بملفاتها', () async {
      final p = makePack();
      final out = PackBundle.write(p, packDir(), '${tmp.path}/in.laqta');

      final imported = await Store.i.importBundle(out.path);
      expect(imported.name, 'حزمتي');
      expect(imported.stickers.length, 2);
      expect(Store.i.packs.length, 1);
      final dir = Store.i.packDir(imported);
      for (final s in imported.stickers) {
        expect(File('${dir.path}/${s.webp}').existsSync(), isTrue,
            reason: 'صورة ${s.id} اتكتبت');
      }
      expect(File('${dir.path}/a.opus').existsSync(), isTrue);
      expect(imported.imageDataVersion, greaterThan(1));
    });

    test('اسم متعارض ⇒ حزمة تانية باسم (2) والأصل زي ما هو', () async {
      final p = makePack();
      final out = PackBundle.write(p, packDir(), '${tmp.path}/in2.laqta');
      final first = await Store.i.importBundle(out.path);
      final second = await Store.i.importBundle(out.path);
      expect(first.name, 'حزمتي');
      expect(second.name, 'حزمتي (2)');
      expect(Store.i.packs.length, 2);
      expect(Store.i.packs.first.stickers.length, 2, reason: 'الأولى زي ما هي');
    });

    test('ملف خبيث ⇒ استثناء ومفيش حزمة جديدة', () async {
      final files = goodManifest();
      files['../evil.webp'] = List.filled(10, 1);
      final f = buildZip('bad.laqta', files);
      await expectLater(
        Store.i.importBundle(f.path),
        throwsA(isA<BundleError>()),
      );
      expect(Store.i.packs, isEmpty, reason: 'مفيش نص حزمة اتعملت');
    });

    test('ملف مش حزمة ⇒ استثناء ومفيش حزمة جديدة', () async {
      final f = File('${tmp.path}/junk.laqta')..writeAsStringSync('مش حزمة');
      await expectLater(
        Store.i.importBundle(f.path),
        throwsA(isA<BundleError>()),
      );
      expect(Store.i.packs, isEmpty);
    });
  });
}

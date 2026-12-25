import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/media_cache.dart';

/// بند ١١: كاش الفيديو بمفتاح الرابط + مسح تلقائي ٧ أيام + حد أقصى + مسح يدوي.
void main() {
  test('مفتاح الرابط ثابت ومختلف لكل رابط', () {
    final a = MediaCache.keyFor('https://x.com/v/1');
    final b = MediaCache.keyFor('https://x.com/v/1 ');
    final c = MediaCache.keyFor('https://x.com/v/2');
    expect(a, b, reason: 'المسافات الزايدة مش بتغيّر المفتاح');
    expect(a, isNot(c));
    expect(a.length, 16);
    expect(MediaCache.fileNameFor('https://x.com/v/1'), '$a.mp4');
  });

  test('المسح التلقائي: الأقدم من ٧ أيام بيتشال والباقي يفضل', () {
    final now = DateTime(2026, 12, 25);
    final files = [
      (name: 'old.mp4', bytes: 10, modified: now.subtract(const Duration(days: 8))),
      (name: 'edge.mp4', bytes: 10, modified: now.subtract(const Duration(days: 7))),
      (name: 'fresh.mp4', bytes: 10, modified: now.subtract(const Duration(days: 2))),
    ];
    final out = MediaCache.planPurge(files, now: now);
    expect(out, containsAll(['old.mp4', 'edge.mp4']));
    expect(out, isNot(contains('fresh.mp4')));
  });

  test('الحد الأقصى: بيشيل الأقدم الأول لحد ما الحجم يرجع تحت الحد', () {
    final now = DateTime(2026, 12, 25);
    final files = [
      (name: 'a.mp4', bytes: 60, modified: now.subtract(const Duration(hours: 3))),
      (name: 'b.mp4', bytes: 60, modified: now.subtract(const Duration(hours: 2))),
      (name: 'c.mp4', bytes: 60, modified: now.subtract(const Duration(hours: 1))),
    ];
    final out = MediaCache.planPurge(files, now: now, overMaxBytes: 130);
    expect(out, ['a.mp4'], reason: 'شيل أقدم واحد (١٨٠ ← ١٢٠) وخلاص');
  });

  test('على القرص: put / lookup / purge / clear', () {
    final tmp = Directory.systemTemp.createTempSync('laqta_cache');
    MediaCache.i.init(tmp);
    final src = File('${tmp.path}/dl.mp4')..writeAsBytesSync(List.filled(32, 5));
    const link = 'https://x.com/watch?v=abc';

    expect(MediaCache.i.lookup(link), isNull, reason: 'مفيش حاجة قبل التنزيل');

    final put = MediaCache.i.put(link, src);
    expect(put, completes);
    return put.then((f) async {
      expect(f, isNotNull);
      final hit = MediaCache.i.lookup(link);
      expect(hit, isNotNull, reason: 'نفس الرابط بقى في الكاش');
      expect(hit!.readAsBytesSync().length, 32);
      expect(MediaCache.i.sizeBytes, 32);

      // ملف قديم: بنقدّم وقته ٨ أيام، والمسح التلقائي لازم يشيله.
      hit.setLastModifiedSync(DateTime.now().subtract(const Duration(days: 8)));
      expect(MediaCache.i.purge(), 1);
      expect(MediaCache.i.lookup(link), isNull);

      // مسح يدوي
      await MediaCache.i.put(link, src);
      expect(MediaCache.i.sizeBytes, greaterThan(0));
      expect(MediaCache.i.clear(), greaterThan(0));
      expect(MediaCache.i.sizeBytes, 0);
    });
  });
}

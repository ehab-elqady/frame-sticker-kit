import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/models.dart';
import 'package:laqta/sticker_filter.dart';

/// بند ٧: فلتر بالوصف/الإيموجي + تحديد الكل (المحدد هو اللي بيتنقل).
void main() {
  Sticker st(String id, {String desc = '', List<String> emojis = const ['😀']}) =>
      Sticker(id: id, webp: '$id.webp', emojis: emojis, description: desc);

  group('دالة الفلتر', () {
    final list = [
      st('a', desc: 'قطة بتضحك', emojis: ['😹']),
      st('b', desc: 'كلب', emojis: ['🐶']),
      st('c', desc: '', emojis: ['🔥']),
    ];

    test('بالوصف', () {
      expect(filterStickers(list, 'قطة').map((e) => e.id), ['a']);
    });
    test('بالإيموجي', () {
      expect(filterStickers(list, '🔥').map((e) => e.id), ['c']);
    });
    test('فاضي = الكل', () {
      expect(filterStickers(list, '   ').length, 3);
    });
    test('مفيش نتيجة', () {
      expect(filterStickers(list, 'زرافة'), isEmpty);
    });
  });

  test('تحديد الكل على نتيجة الفلتر → النقل بياخد المفلتر بس', () {
    final src = Pack(id: 'src', name: 'المصدر', stickers: [
      st('a', desc: 'قطة بتضحك'),
      st('b', desc: 'كلب'),
      st('c', desc: 'قطة نايمة'),
    ]);
    final dst = Pack(id: 'dst', name: 'الهدف');
    // نفس اللي زرار «تحديد الكل» بيعمله: بياخد المعروض بعد الفلتر.
    final ids = filterStickers(src.stickers, 'قطة').map((e) => e.id).toSet();
    expect(ids, {'a', 'c'});
    for (final id in ids) {
      final s = src.stickers.firstWhere((x) => x.id == id);
      dst.stickers.add(s);
      src.stickers.removeWhere((x) => x.id == id);
    }
    expect(src.stickers.map((e) => e.id).toList(), ['b'], reason: 'اللي مش مفلتر فضل مكانه');
    expect(dst.stickers.map((e) => e.id).toList(), ['a', 'c'], reason: 'النقل الجماعي نُفّذ على المفلتر');
  });
}

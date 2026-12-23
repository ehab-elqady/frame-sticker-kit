import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/models.dart';

/// بند ٢ (٢٣/١٢): النقل لمجموعة تانية والحذف الجماعي — المنطق اللي على الموديل،
/// لأن الملفات بتتلمس من الشاشة نفسها.
void main() {
  Sticker s(String id, {bool pinned = false}) =>
      Sticker(id: id, webp: '$id.webp', opus: '$id.opus', pinned: pinned);

  Pack twoPacks() => Pack(id: 'src', name: 'المصدر', stickers: [s('a'), s('b'), s('c')]);

  test('النقل بيشيل من المصدر ويضيف في الهدف بنفس الترتيب', () {
    final src = twoPacks();
    final dst = Pack(id: 'dst', name: 'الهدف');
    final ids = ['a', 'c'];
    for (final id in ids) {
      final st = src.stickers.firstWhere((x) => x.id == id);
      dst.stickers.add(Sticker(
        id: st.id, webp: st.webp, opus: st.opus,
        emojis: List<String>.from(st.emojis), durationMs: st.durationMs, pinned: st.pinned,
      ));
      src.stickers.removeWhere((x) => x.id == id);
    }
    expect(src.stickers.map((x) => x.id).toList(), ['b']);
    expect(dst.stickers.map((x) => x.id).toList(), ['a', 'c']);
  });

  test('النقل بيحافظ على التثبيت والإيموجي', () {
    final src = Pack(id: 'src', name: 'المصدر', stickers: [
      Sticker(id: 'a', webp: 'a.webp', emojis: ['🔥', '👍'], pinned: true),
    ]);
    final dst = Pack(id: 'dst', name: 'الهدف');
    final st = src.stickers.first;
    dst.stickers.add(Sticker(
      id: st.id, webp: st.webp, opus: st.opus,
      emojis: List<String>.from(st.emojis), durationMs: st.durationMs, pinned: st.pinned,
    ));
    src.stickers.removeWhere((x) => x.id == st.id);
    expect(dst.stickers.single.pinned, isTrue);
    expect(dst.stickers.single.emojis, ['🔥', '👍']);
    expect(src.stickers, isEmpty);
  });

  test('الحذف الجماعي بيشيل المحدد بس ويسيب الباقي بترتيبه', () {
    final p = twoPacks();
    final ids = {'a', 'b'};
    p.stickers.removeWhere((x) => ids.contains(x.id));
    expect(p.stickers.map((x) => x.id).toList(), ['c']);
  });

  test('حذف الكل بيسيب حزمة فاضية مش بيبوّظ الحزمة', () {
    final p = twoPacks();
    p.stickers.removeWhere((x) => true);
    expect(p.stickers, isEmpty);
    expect(p.count, 0);
    expect(p.canExport, isFalse);
  });
}

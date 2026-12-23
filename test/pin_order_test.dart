import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/models.dart';

/// التثبيت بيقدّم بس — مش بيرتّب القائمة من الأول.
/// 2026-12-23، طلب إيهاب (بند ٣ و٤ من الإضافات العشرة).
void main() {
  Sticker s(String id, {bool pinned = false}) =>
      Sticker(id: id, webp: '$id.webp', pinned: pinned);

  test('الملصق المثبّت بيطلع الأول وباقي الترتيب زي ما هو', () {
    final pack = Pack(id: 'p1', name: 'حزمة', stickers: [s('a'), s('b', pinned: true), s('c')]);
    final ordered = [
      ...pack.stickers.where((x) => x.pinned),
      ...pack.stickers.where((x) => !x.pinned),
    ];
    expect(ordered.map((x) => x.id).toList(), ['b', 'a', 'c']);
  });

  test('ترتيب المستخدم مش بيتغيّر لما مفيش تثبيت', () {
    final pack = Pack(id: 'p1', name: 'حزمة', stickers: [s('a'), s('b'), s('c')]);
    final ordered = [
      ...pack.stickers.where((x) => x.pinned),
      ...pack.stickers.where((x) => !x.pinned),
    ];
    expect(ordered.map((x) => x.id).toList(), ['a', 'b', 'c']);
  });

  test('الحزمة المثبّتة بتطلع الأول وترتيب الباقي زي ما هو', () {
    final a = Pack(id: 'a', name: 'أ');
    final b = Pack(id: 'b', name: 'ب', pinned: true);
    final c = Pack(id: 'c', name: 'ج');
    final list = [a, b, c];
    final ordered = [
      ...list.where((x) => x.pinned),
      ...list.where((x) => !x.pinned),
    ];
    expect(ordered.map((x) => x.id).toList(), ['b', 'a', 'c']);
  });

  test('pinned بيتحفظ ويرجع في الـJSON', () {
    final pack = Pack(id: 'p1', name: 'حزمة', pinned: true, stickers: [s('a', pinned: true)]);
    final back = Pack.fromJson(jsonDecode(pack.encode()) as Map<String, dynamic>);
    expect(back.pinned, isTrue);
    expect(back.stickers.first.pinned, isTrue);
  });

  test('ملف قديم من غير مفتاح pinned بيتقرا عادي ومش بيرمي حاجة', () {
    final old = {
      'id': 'p1',
      'name': 'حزمة قديمة',
      'author': 'لقطة',
      'stickers': [
        {'id': 'a', 'webp': 'a.webp', 'opus': null, 'emoji': '😀', 'durationMs': 1200},
      ],
    };
    final pack = Pack.fromJson(old);
    expect(pack.pinned, isFalse);
    expect(pack.stickers.length, 1);
    expect(pack.stickers.first.id, 'a');
    expect(pack.stickers.first.durationMs, 1200);
    expect(pack.stickers.first.pinned, isFalse);
  });
}

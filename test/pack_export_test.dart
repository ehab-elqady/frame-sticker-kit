import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/models.dart';
import 'package:laqta/pack_export.dart';

/// بند ٦ — تصدير أكتر من حزمة: إعلان واحد للمجموعة، والنتيجة بتقول مين نجح ومين لأ.
void main() {
  Pack p(String id, String name) => Pack(id: id, name: name);

  test('كلهم نجحوا ⇒ رسالة واحدة بالعدد', () async {
    final out = await PackExport.exportMany(
      [p('a', 'حزمة أ'), p('b', 'حزمة ب'), p('c', 'حزمة ج')],
      (pack) async => true,
    );
    expect(out.added.length, 3);
    expect(out.failed, isEmpty);
    expect(out.message, 'اتضافت 3 حزمة لواتساب.');
  });

  test('واحدة فشلت ⇒ الرسالة بتسميها، والباقي بيتضاف', () async {
    final out = await PackExport.exportMany(
      [p('a', 'حزمة أ'), p('b', 'حزمة ب'), p('c', 'حزمة ج')],
      (pack) async => pack.id != 'b',
    );
    expect(out.added, ['حزمة أ', 'حزمة ج']);
    expect(out.failed.single.name, 'حزمة ب');
    expect(out.message, contains('اتضافت 2 من 3'));
    expect(out.message, contains('«حزمة ب»'));
  });

  test('كلهم فشلوا ⇒ رسالة واضحة ومفيش أسماء مبعثرة', () async {
    final out = await PackExport.exportMany(
      [p('a', 'أ'), p('b', 'ب')],
      (pack) async => false,
    );
    expect(out.noneOk, isTrue);
    expect(out.message, 'مفيش حزمة اتضافت. جرّب تفتح واتساب وتضيفهم من هناك.');
  });

  test('استثناء في حزمة مابيوقفش الباقي', () async {
    final out = await PackExport.exportMany(
      [p('a', 'أ'), p('b', 'ب'), p('c', 'ج')],
      (pack) async {
        if (pack.id == 'a') throw StateError('واتساب مش موجود');
        return true;
      },
    );
    expect(out.added, ['ب', 'ج']);
    expect(out.failed.single.name, 'أ');
    expect(out.failed.single.error, contains('واتساب'));
  });

  test('الترتيب بيتحفظ والتقدّم بيتنادى لكل حزمة', () async {
    final seen = <String>[];
    final out = await PackExport.exportMany(
      [p('1', 'واحدة'), p('2', 'اتنين'), p('3', 'تلاتة')],
      (pack) async {
        seen.add(pack.id);
        return true;
      },
      onProgress: (pack, i, total) => seen.add('$i/$total'),
    );
    expect(out.added, ['واحدة', 'اتنين', 'تلاتة']);
    expect(seen, ['1/3', '1', '2/3', '2', '3/3', '3']);
  });

  test('مفيش حزم ⇒ رسالة بتقول كده', () async {
    final out = await PackExport.exportMany([], (pack) async => true);
    expect(out.message, 'مفيش حزم اتحددت.');
  });
}

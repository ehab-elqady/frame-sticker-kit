import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/models.dart';
import 'package:laqta/screens/pack_screen.dart';
import 'package:laqta/store.dart';
import 'package:laqta/theme.dart';

/// شاشة الحزمة: فلتر + تحديد الكل.
///
/// سبب التعليق اللي اتشخّص: `Store.save()` بينتظر كتابة ملف حقيقية
/// (`store.dart:58-62`)، وأي I/O حقيقي جوّه اختبار ودجت لازم يتنفّذ جوه
/// `tester.runAsync` — برّاه بيستنى للأبد في الـfake async zone.
/// عشان كده التجهيز كله جوه runAsync، والـpump برّه بمدد محددة.
void main() {
  testWidgets('فلتر بالوصف + تحديد الكل', (tester) async {
    late String packId;
    await tester.runAsync(() async {
      final tmp = Directory.systemTemp.createTempSync('laqta_packui');
      Store.i.rootOverride = tmp.path;
      Store.i.packs.clear();
      await Store.i.init();
      final p = await Store.i.createPack('حزمة');
      final png = File('test/fixtures/photo.png').readAsBytesSync();
      for (final s in [
        Sticker(id: 'a', webp: 'a.webp', description: 'قطة بتضحك'),
        Sticker(id: 'b', webp: 'b.webp', description: 'كلب'),
        Sticker(id: 'c', webp: 'c.webp', description: 'قطة نايمة'),
      ]) {
        p.stickers.add(s);
        File('${Store.i.packDir(p).path}/${s.id}.webp').writeAsBytesSync(png);
      }
      await Store.i.save();
      packId = p.id;
    });

    await tester.pumpWidget(MaterialApp(
      theme: T.theme(),
      home: PackScreen(packId: packId),
    ));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const Key('pack-filter')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('pack-filter')), 'قطة');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('2 من 3'), findsOneWidget, reason: 'الفلتر شغال على الوصف');

    await tester.tap(find.textContaining('تحديد الكل').first);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('2 محددين'), findsOneWidget,
        reason: 'تحديد الكل بياخد النتيجة المفلترة بس');

    await tester.tap(find.textContaining('إلغاء الاختيار'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('pack-filter')), findsOneWidget);
  });
}

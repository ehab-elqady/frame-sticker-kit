import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/download_log.dart';
import 'package:laqta/screens/download_log_screen.dart';
import 'package:laqta/theme.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('laqta-dl-');
    DownloadLog.i.resetForTests();
    await DownloadLog.i.init(dir);
    DownloadLog.i.entries.clear();
  });

  tearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('كل محاولة بتتسجل بحالتها وسببها', () {
    final a = DownloadLog.i.start('https://facebook.com/reel/1');
    DownloadLog.i.finish(a, DownloadStatus.complete);
    final b = DownloadLog.i.start('https://facebook.com/reel/2');
    DownloadLog.i.finish(b, DownloadStatus.failed, reason: 'الرابط مالقاش فيديو');
    final c = DownloadLog.i.start('https://facebook.com/reel/3');
    DownloadLog.i.finish(c, DownloadStatus.stopped, reason: 'الشاشة اتقفلت');

    expect(DownloadLog.i.entries.length, 3);
    expect(DownloadLog.i.countOf(DownloadStatus.complete), 1);
    expect(DownloadLog.i.countOf(DownloadStatus.failed), 1);
    expect(DownloadLog.i.countOf(DownloadStatus.stopped), 1);
    expect(DownloadLog.i.byId(b)!.reason, 'الرابط مالقاش فيديو');
    expect(DownloadLog.i.byId(a)!.endedAt, isNotNull);
    // الأحدث الأول.
    expect(DownloadLog.i.entries.first.source, endsWith('/3'));
  });

  test('السجل بيتحفظ على الجهاز وبيترجع زي ما هو', () async {
    final a = DownloadLog.i.start('https://x.test/one');
    DownloadLog.i.finish(a, DownloadStatus.complete);
    final f = File('${dir.path}/downloads.json');
    expect(f.existsSync(), isTrue);
    final raw = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
    expect((raw['entries'] as List).length, 1);

    // نسخة تانية من السجل بتقرا نفس الملف (زي ما بيحصل لما التطبيق يفتح تاني).
    DownloadLog.i.entries.clear();
    DownloadLog.i.resetForTests();
    await DownloadLog.i.init(dir);
    expect(DownloadLog.i.entries.length, 1);
    expect(DownloadLog.i.entries.first.source, 'https://x.test/one');
    expect(DownloadLog.i.entries.first.status, DownloadStatus.complete);
  });

  test('packs.json مش بيتلمس ومفيش ترحيل', () async {
    final packs = File('${dir.path}/packs.json');
    packs.writeAsStringSync('[{"id":"p1","name":"حزمة","stickers":[]}]');
    final before = packs.readAsStringSync();
    final id = DownloadLog.i.start('https://x.test/two');
    DownloadLog.i.finish(id, DownloadStatus.complete);
    expect(packs.readAsStringSync(), before, reason: 'الملف القديم زي ما هو');
    expect(File('${dir.path}/downloads.json').existsSync(), isTrue);
  });

  test('ملف تالف: بيتحفظ نسخة منه والتطبيق بيكمّل', () async {
    final f = File('${dir.path}/downloads.json');
    f.writeAsStringSync('{ده مش JSON');
    DownloadLog.i.resetForTests();
    await DownloadLog.i.init(dir);
    expect(DownloadLog.i.entries, isEmpty);
    final backups = dir
        .listSync()
        .whereType<File>()
        .where((e) => e.path.contains('.broken-'))
        .toList();
    expect(backups.length, 1, reason: 'البيانات القديمة بتتحفظ مش بتتمسح');
    expect(backups.first.readAsStringSync(), '{ده مش JSON');
    // ولسه بيقدر يكتب محاولة جديدة.
    DownloadLog.i.start('https://x.test/three');
    expect(DownloadLog.i.entries.length, 1);
  });

  test('حذف المحدد والحذف الكلي', () {
    final a = DownloadLog.i.start('a');
    final b = DownloadLog.i.start('b');
    DownloadLog.i.start('c');
    DownloadLog.i.deleteIds([a, b]);
    expect(DownloadLog.i.entries.map((e) => e.source), ['c']);
    DownloadLog.i.clear();
    expect(DownloadLog.i.entries, isEmpty);
  });

  testWidgets('الشاشة: فلتر وحذف جماعي بعد تأكيد', (tester) async {
    final ok = DownloadLog.i.start('https://facebook.com/reel/10');
    DownloadLog.i.finish(ok, DownloadStatus.complete);
    final bad = DownloadLog.i.start('https://facebook.com/reel/11');
    DownloadLog.i.finish(bad, DownloadStatus.failed, reason: 'التنزيل فشل');

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const DownloadLogScreen(),
    ));
    await tester.pumpAndSettle();

    // الكل ظاهر.
    expect(find.text('https://facebook.com/reel/10'), findsOneWidget);
    expect(find.text('https://facebook.com/reel/11'), findsOneWidget);
    expect(find.text('التنزيل فشل'), findsOneWidget);

    // فلتر «فاشل» بيخفي المكتمل.
    await tester.tap(find.byKey(const Key('log-filter-failed')));
    await tester.pumpAndSettle();
    expect(find.text('https://facebook.com/reel/10'), findsNothing);
    expect(find.text('https://facebook.com/reel/11'), findsOneWidget);

    // تحديد الصف بيظهر شريط «1 محددين».
    await tester.tap(find.byKey(Key('log-row-$bad')));
    await tester.pumpAndSettle();
    expect(find.text('1 محددين'), findsOneWidget);

    // الحذف بيسأل الأول.
    await tester.tap(find.byKey(const Key('log-delete-selected')));
    await tester.pumpAndSettle();
    expect(find.text('حذف 1 من السجل؟'), findsOneWidget);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(DownloadLog.i.entries.length, 2, reason: 'إلغاء = مفيش حذف');

    // وبعد التأكيد بيتحذف.
    await tester.tap(find.byKey(const Key('log-delete-selected')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف (1)'));
    await tester.pumpAndSettle();
    expect(DownloadLog.i.entries.length, 1);
    expect(DownloadLog.i.entries.first.source, 'https://facebook.com/reel/10');
  });
}

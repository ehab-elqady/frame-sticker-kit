import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/download_log.dart';
import 'package:laqta/media_cache.dart';
import 'package:laqta/screens/download_log_screen.dart';
import 'package:laqta/store.dart';
import 'package:laqta/theme.dart';

/// بند ١١: مسار الفيديو في سطر السجل + جلب سريع من الكاش + «مش في الكاش».
void main() {
  late Directory tmp;
  const link = 'https://www.facebook.com/reel/999';

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('laqta_logpath');
    Store.i.rootOverride = tmp.path;
    Store.i.packs.clear();
    await Store.i.init();
    MediaCache.i.init(Store.i.root);
    DownloadLog.i.resetForTests();
    await DownloadLog.i.init(Store.i.root);
    DownloadLog.i.entries.clear();
  });

  test('المسار بيتحفظ في السطر ويرجع بعد إعادة القراءة', () async {
    final id = DownloadLog.i.start(link);
    final f = File('${tmp.path}/v.mp4')..writeAsBytesSync(List.filled(16, 1));
    DownloadLog.i.finish(id, DownloadStatus.complete, path: f.path);
    expect(DownloadLog.i.byId(id)!.path, f.path);

    DownloadLog.i.resetForTests();
    await DownloadLog.i.init(Store.i.root);
    expect(DownloadLog.i.entries.single.path, f.path);
  });

  test('سطر قديم من غير مسار: بيتقرا فاضي مش crash', () async {
    final fresh = Directory.systemTemp.createTempSync('laqta_oldlog');
    final f = File('${fresh.path}/downloads.json');
    f.writeAsStringSync(
        '[{"id":"old","source":"$link","startedAt":1,"status":"complete","reason":""}]');
    DownloadLog.i.resetForTests();
    await DownloadLog.i.init(fresh);
    expect(DownloadLog.i.entries.single.path, '');
  });

  testWidgets('السطر بيقول «جاهز من الكاش» أو «مش في الكاش» + زرار إعادة تحميل', (tester) async {
    final a = DownloadLog.i.start(link);
    late String putPath;
    await tester.runAsync(() async {
      final cached = File('${tmp.path}/c.mp4')..writeAsBytesSync(List.filled(8, 2));
      final put = await MediaCache.i.put(link, cached);
      putPath = put!.path;
    });
    DownloadLog.i.finish(a, DownloadStatus.complete, path: putPath);

    final b = DownloadLog.i.start('https://www.tiktok.com/@x/video/1');
    DownloadLog.i.finish(b, DownloadStatus.complete, path: '${tmp.path}/gone.mp4');

    await tester.pumpWidget(MaterialApp(
      theme: T.theme(),
      home: const DownloadLogScreen(),
    ));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('جاهز من الكاش'), findsOneWidget, reason: 'الملف موجود');
    expect(find.text('مش في الكاش'), findsOneWidget, reason: 'الملف اتمسح');
    expect(find.byKey(Key('log-reload-$b')), findsOneWidget,
        reason: 'زرار إعادة تحميل للسطر الناقص');
  });
}

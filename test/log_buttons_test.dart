import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/download_log.dart';
import 'package:laqta/media_cache.dart';
import 'package:laqta/screens/download_log_screen.dart';
import 'package:laqta/store.dart';
import 'package:laqta/theme.dart';

/// بند ١١ (المكمّل): زراير السجل — نسخ الرابط · فتح في المحرر · امسح الكاش.
void main() {
  late Directory tmp;
  const link = 'https://www.facebook.com/reel/123';

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('laqta_logbtn');
    Store.i.rootOverride = tmp.path;
    Store.i.packs.clear();
    await Store.i.init();
    MediaCache.i.init(Store.i.root);
    DownloadLog.i.resetForTests();
    await DownloadLog.i.init(Store.i.root);
    DownloadLog.i.entries.clear();
    final id = DownloadLog.i.start(link);
    DownloadLog.i.finish(id, DownloadStatus.complete);
  });

  testWidgets('«انسخ الرابط» بينسخ الرابط فعلاً في الكليب بورد', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );

    await tester.pumpWidget(MaterialApp(
      theme: T.theme(),
      home: const DownloadLogScreen(),
    ));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('انسخ الرابط'), findsOneWidget);
    await tester.tap(find.text('انسخ الرابط'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(copied, link, reason: 'الرابط اللي في السجل هو اللي اتنسخ');
  });

  testWidgets('«افتح في المحرر» بيظهر بس لما الملف في الكاش ويفتح المحرر', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: T.theme(),
      home: const DownloadLogScreen(),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('افتح في المحرر'), findsNothing,
        reason: 'مفيش ملف في الكاش ⇒ مفيش زرار فتح');

    // بنحط ملف في الكاش بمفتاح نفس الرابط.
    await tester.runAsync(() async {
      final src = File('${tmp.path}/dl.mp4')..writeAsBytesSync(List.filled(64, 3));
      await MediaCache.i.put(link, src);
    });

    await tester.pumpWidget(MaterialApp(
      theme: T.theme(),
      home: const DownloadLogScreen(),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('افتح في المحرر'), findsOneWidget);
  });

  testWidgets('«امسح الكاش» بيسأل وبيمسح فعلاً', (tester) async {
    await tester.runAsync(() async {
      final src = File('${tmp.path}/dl2.mp4')..writeAsBytesSync(List.filled(32, 4));
      await MediaCache.i.put('https://x/y', src);
    });
    expect(MediaCache.i.sizeBytes, greaterThan(0));

    await tester.pumpWidget(MaterialApp(
      theme: T.theme(),
      home: const DownloadLogScreen(),
    ));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byKey(const Key('clear-cache')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('امسح الكاش؟'), findsOneWidget, reason: 'فيه تأكيد قبل المسح');

    await tester.tap(find.text('امسح'));
    await tester.runAsync(() async {
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 200));
    expect(MediaCache.i.sizeBytes, 0, reason: 'الكاش اتمسح فعلاً');
  });

  testWidgets('«حذف الكل» بيسأل وبيمسح كل السجل', (tester) async {
    final id2 = DownloadLog.i.start('https://www.tiktok.com/@x/video/9');
    DownloadLog.i.finish(id2, DownloadStatus.failed, reason: 'مفيش فيديو');
    expect(DownloadLog.i.entries.length, 2);

    await tester.pumpWidget(MaterialApp(
      theme: T.theme(),
      home: const DownloadLogScreen(),
    ));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byKey(const Key('log-delete-all')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('حذف 2 من السجل؟'), findsOneWidget);

    await tester.tap(find.text('حذف (2)'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(DownloadLog.i.entries, isEmpty, reason: 'السجل اتمسح كله');
  });
}

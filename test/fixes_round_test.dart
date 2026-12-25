import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/app_info.dart';
import 'package:laqta/download_log.dart';
import 'package:laqta/screens/download_log_screen.dart';
import 'package:laqta/store.dart';
import 'package:laqta/theme.dart';

/// إصلاحات ما بعد الجرد: تاريخ السجل · رقم النسخة · علامة ×.
void main() {
  testWidgets('تاريخ السجل معزول وباتجاه LTR (مش مقلوب)', (tester) async {
    late String when;
    await tester.runAsync(() async {
      final tmp = Directory.systemTemp.createTempSync('laqta_fix');
      Store.i.rootOverride = tmp.path;
      Store.i.packs.clear();
      await Store.i.init();
      DownloadLog.i.resetForTests();
      await DownloadLog.i.init(Store.i.root);
      final id = DownloadLog.i.start('https://www.facebook.com/reel/1');
      DownloadLog.i.finish(id, DownloadStatus.complete);
      when = '2026-12-25'; // التاريخ بيتولد من وقت التشغيل، فبنتأكد من الشكل
    });

    await tester.pumpWidget(MaterialApp(
      theme: T.theme(),
      home: const DownloadLogScreen(),
    ));
    await tester.pump(const Duration(milliseconds: 100));

    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .where((t) => (t.data ?? '').contains(when))
        .toList();
    expect(texts, isNotEmpty, reason: 'سطر فيه التاريخ لازم يكون موجود');
    final d = texts.first.data!;
    expect(d.startsWith('\u2066'), isTrue, reason: 'بداية عزل LRI');
    expect(d.endsWith('\u2069'), isTrue, reason: 'نهاية عزل PDI');
    expect(RegExp(r'^\u2066\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2}\u2069$').hasMatch(d), isTrue,
        reason: 'الشكل YYYY-MM-DD HH:MM — التاريخ قبل الوقت، مش مقلوب');
    expect(texts.first.textDirection, TextDirection.ltr);
  });

  test('رقم النسخة في الكود مطابق لـpubspec', () {
    final pub = File('pubspec.yaml').readAsStringSync();
    final m = RegExp(r'^version:\s*([0-9.]+)\+(\d+)', multiLine: true).firstMatch(pub);
    expect(m, isNotNull, reason: 'pubspec فيه version');
    expect(m!.group(1), AppInfo.appVersion,
        reason: 'AppInfo.appVersion لازم يطابق نسخة pubspec');
    expect(AppInfo.versionLabel, '${AppInfo.appVersion} (${AppInfo.appBuildNumber})');
  });

  test('مفيش علامة × في نصوص الواجهة (بتطلع مربع فاضي في خط عربي)', () {
    final hits = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.startsWith('//')) continue;
        if (line.contains('×')) hits.add('${f.path}:${i + 1}');
      }
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });
}

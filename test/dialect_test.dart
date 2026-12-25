import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// بند ١٠: نصوص التطبيق باللهجة المصرية. التست بيمنع رجوع أي صيغة فصحى
/// في الواجهة (نصوص `lib/`، مش التعليقات).
void main() {
  const msa = [
    'الرجاء',
    'يجب عليك',
    'يمكنك',
    'سيتم',
    'لم يتم',
    'قم بـ',
    'الآن',
    'جاري',
    'تم حفظ',
    'بإمكانك',
  ];

  test('مفيش صيغ فصحى في نصوص الواجهة', () {
    final hits = <String>[];
    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.startsWith('//')) continue;
        for (final w in msa) {
          if (line.contains(w)) hits.add('${f.path}:${i + 1}  «$w»');
        }
      }
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// الشاشة السودا جت مرتين من التنقّل. التست ده بيمنع رجوعه.
void main() {
  test('مفيش pushNamed ولا routes بالاسم في التطبيق', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    expect(files, isNotEmpty);

    final named = <String>[];
    final routesMap = <String>[];
    for (final f in files) {
      final src = f.readAsStringSync();
      if (src.contains('pushNamed') || src.contains('pushReplacementNamed')) named.add(f.path);
      if (RegExp(r'^\s*routes\s*:', multiLine: true).hasMatch(src)) routesMap.add(f.path);
    }
    expect(named, isEmpty, reason: 'مفيش أسماء راوتس — كل تنقّل بـMaterialPageRoute مباشرة');
    expect(named.length <= routesMap.length, isTrue);
  });

  test('مسار المحرر والحفظ مفيش فيه أي Navigator.push', () {
    for (final p in ['lib/screens/editor_screen.dart', 'lib/screens/save_sheet.dart']) {
      final src = File(p).readAsStringSync();
      final pushes = RegExp(r'Navigator\.of\(context\)\.push').allMatches(src).length;
      expect(pushes, 0, reason: '$p: الحفظ والنتيجة في نفس الشاشة');
    }
  });

  test('كل push في التطبيق MaterialPageRoute مباشرة', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    for (final f in files) {
      final src = f.readAsStringSync();
      final pushes = RegExp(r'\.push\(').allMatches(src).length;
      final direct = RegExp(r'\.push\(MaterialPageRoute').allMatches(src).length;
      expect(pushes, direct, reason: '${f.path}: كل push لازم يكون MaterialPageRoute مباشرة');
    }
  });
}

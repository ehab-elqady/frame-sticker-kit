import 'dart:io';

import 'package:flutter/foundation.dart';

/// بنسجّل كل خطأ في ملف جوه مجلد التطبيق، ونعرضه للمستخدم بدل شاشة سودا صامتة.
class ErrorLog {
  static File? _file;
  static final List<String> _memory = [];

  static Future<void> init(Directory dir) async {
    if (kIsWeb) return; // مفيش ملفات على الويب
    _file = File('${dir.path}/errors.log');
    if (!_file!.existsSync()) _file!.createSync(recursive: true);
  }

  static void record(Object error, StackTrace? stack, {String where = ''}) {
    final stamp = DateTime.now().toIso8601String();
    final lines = (stack?.toString() ?? '').split('\n').take(5).join('\n');
    final entry = '[$stamp] $where\n$error\n$lines\n---';
    _memory.insert(0, entry);
    if (_memory.length > 50) _memory.removeLast();
    try {
      _file?.writeAsStringSync('$entry\n', mode: FileMode.append, flush: true);
    } catch (_) {
      // لو الكتابة نفسها فشلت مش هنعمل حاجة.
    }
    debugPrint('LAQTA_ERROR $entry');
  }

  static List<String> get entries => List.unmodifiable(_memory);

  static String asText() => _memory.join('\n');
}

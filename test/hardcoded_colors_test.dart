import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// حارس الألوان المحفورة: أي لون ثابت جديد في الواجهة بيفشّل الاختبار.
///
/// الاستثناءات كلها **مش واجهة**: ألوان بتترسم جوه صورة الستيكر نفسه، أو
/// علامات بتتحط فوق صورة المستخدم، أو ألوان بتاعة الوضعين مع بعض.
/// أي ملف جديد فيه لون محفور لازم يتضاف هنا بسبب مكتوب.
const allowed = <String, String>{
  'lib/theme.dart': 'التوكنز نفسها — المصدر الوحيد للألوان',
  'lib/ui_state.dart': 'ألوان الحالة معرّفة للوضعين مع بعض (bg/fg لكل واحد)',
  'lib/logo_stamp.dart': 'بتترسم جوه PNG المصدّر، مش واجهة',
  'lib/text_png.dart': 'بتترسم جوه PNG المصدّر، مش واجهة',
  'lib/text_overlay.dart': 'ألوان نص الستيكر اللي المستخدم بيختارها — محتوى',
  'lib/widgets/text_layer.dart': 'حدود/ظل طبقة النص جوه الصورة — محتوى',
  'lib/widgets/text_panel.dart': 'بالِت ألوان نص الستيكر اللي المستخدم بيختار منها',
  'lib/screens/pick_screen.dart': 'رسمة الشاشة الأولى التوضيحية (كروت ووجوه)',
  'lib/widgets/trim_bar.dart': 'شريط القص فوق الفيديو: مقابض بيضا وظل أسود فوق الصورة',
  'lib/widgets/sticker_preview.dart': 'علامة الصوت + سكريم الحوار فوق صورة الستيكر',
  'lib/screens/editor_screen.dart': 'زر إعادة ضبط القص فوق المسرح (سكريم غامق ثابت)',
  'lib/screens/pack_screen.dart': 'شيب الإيموجي فوق صورة الستيكر (حبر أبيض على حبة غامقة)',
  'lib/main.dart': 'شاشة الخطأ: #B3261E على beige = 6.11 (موثّق في الكود)',
};

/// عدد الألوان الثابتة المتوقع في كل ملف مسموح. الرقم متجمّد: لو حد زوّد
/// لون محفور في ملف مسموح، العدد بيتغير والاختبار بيفشل.
const allowedCount = <String, int>{
  'lib/theme.dart': 41,
  'lib/ui_state.dart': 6,
  'lib/logo_stamp.dart': 2,
  'lib/text_png.dart': 1,
  'lib/text_overlay.dart': 1,
  'lib/widgets/text_layer.dart': 2,
  'lib/widgets/text_panel.dart': 6,
  'lib/screens/pick_screen.dart': 6,
  'lib/widgets/trim_bar.dart': 3,
  'lib/widgets/sticker_preview.dart': 3,
  'lib/screens/editor_screen.dart': 2,
  'lib/screens/pack_screen.dart': 2,
  'lib/main.dart': 1,
};

final _pattern = RegExp(r'Color\(0x|Colors\.(?!transparent\b)[a-zA-Z]+');

void main() {
  test('مفيش ألوان محفورة جديدة في الواجهة', () {
    final offenders = <String>[];
    final seen = <String, int>{};
    final dir = Directory('lib');
    for (final f in dir.listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final rel = f.path.replaceAll('\\', '/');
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        final code = line.split('//').first;
        if (!_pattern.hasMatch(code)) continue;
        seen[rel] = (seen[rel] ?? 0) + 1;
        if (!allowed.containsKey(rel)) {
          offenders.add('$rel:${i + 1}  ${line.trim()}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'ألوان ثابتة في ملفات مش في القائمة — استخدم Pal.of(context) '
            'أو ضيف سبب مكتوب في test/hardcoded_colors_test.dart:\n${offenders.join('\n')}');

    final drift = <String>[];
    for (final path in allowedCount.keys) {
      if ((seen[path] ?? 0) != allowedCount[path]) {
        drift.add('$path: متوقع ${allowedCount[path]}، موجود ${seen[path] ?? 0}');
      }
    }
    expect(drift, isEmpty,
        reason: 'عدد الألوان المحفورة اتغير في ملف مسموح:\n${drift.join('\n')}');
  });

  test('الاستثناءات كلها موجودة فعلًا (مفيش سبب قديم)', () {
    for (final path in allowed.keys) {
      expect(File(path).existsSync(), isTrue, reason: 'الملف $path اتشال — شيل استثناؤه');
    }
  });
}

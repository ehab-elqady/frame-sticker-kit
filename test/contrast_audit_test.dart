import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/app_info.dart';
import 'package:laqta/app_settings.dart';
import 'package:laqta/download_log.dart';
import 'package:laqta/ffmpeg_tools.dart';
import 'package:laqta/fixed_text.dart';
import 'package:laqta/license.dart';
import 'package:laqta/models.dart';
import 'package:laqta/screens/download_log_screen.dart';
import 'package:laqta/screens/fixed_text_screen.dart';
import 'package:laqta/screens/info_screen.dart';
import 'package:laqta/screens/pack_screen.dart';
import 'package:laqta/screens/pick_screen.dart';
import 'package:laqta/screens/settings_screen.dart';
import 'package:laqta/store.dart';
import 'package:laqta/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// تدقيق تباين آلي: بيمشي على شجرة الودجت، بياخد لون كل نص ولون أول خلفية
/// صلبة فوقه، ويحسب النسبة. الحد: ٤.٥:١ للنص العادي و٣:١ للكبير (≥24px أو ≥19 bold).
double _lum(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double ratio(Color a, Color b) {
  final l1 = _lum(a), l2 = _lum(b);
  return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
}

/// أول لون خلفية صلب فوق العنصر (بيمشي لفوق في الشجرة).
Color? _bgAbove(Element e) {
  Color? found;
  e.visitAncestorElements((a) {
    final w = a.widget;
    // الخلفيات الشفافة بتتخطى — بنكمّل لفوق لحد لون صلب فعلاً.
    void take(Color? c) {
      if (c != null && c.a > 0.9) found = c;
    }

    if (w is Container) {
      take(w.color);
    } else if (w is ColoredBox) {
      take(w.color);
    } else if (w is Material) {
      take(w.color);
    } else if (w is DecoratedBox) {
      final d = w.decoration;
      if (d is BoxDecoration) take(d.color);
    } else if (w is Scaffold) {
      take(w.backgroundColor);
    }
    return found == null; // كمّل لفوق لحد ما نلاقي لون
  });
  return found;
}

/// بيرجّع قايمة المخالفات: نص · لون · خلفية · نسبة.
List<String> audit(WidgetTester tester, String screen) {
  final bad = <String>[];
  for (final el in find.byType(RichText).evaluate()) {
    final rp = el.renderObject as RenderParagraph;
    final span = rp.text as TextSpan;
    final color = span.style?.color;
    if (color == null) continue;
    final bg = _bgAbove(el) ?? Pal.light.bg;
    final size = span.style?.fontSize ?? 14;
    final bold = (span.style?.fontWeight ?? FontWeight.w400).index >= FontWeight.w700.index;
    final large = size >= 24 || (bold && size >= 19);
    final need = large ? 3.0 : 4.5;
    final r = ratio(color, bg);
    if (r < need) {
      final txt = (span.text ?? '').trim();
      bad.add('$screen · «${txt.length > 24 ? '${txt.substring(0, 24)}…' : txt}» '
          '${color.toARGB32().toRadixString(16)} على ${bg.toARGB32().toRadixString(16)} = '
          '${r.toStringAsFixed(2)}:1 (المطلوب $need)');
    }
  }
  return bad;
}

/// بيبني الشاشة بالوضعين ويجمع المخالفات.
Future<List<String>> runBoth(
  WidgetTester tester,
  String name,
  Widget Function() build,
) async {
  final out = <String>[];
  for (final b in [Brightness.light, Brightness.dark]) {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(b),
      home: Directionality(textDirection: TextDirection.rtl, child: build()),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    out.addAll(audit(tester, '$name-${b == Brightness.light ? 'light' : 'dark'}'));
  }
  return out;
}

void main() {
  late Directory tmp;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.i.load();
    await License.i.load();
    await AppInfo.i.load();
    await FixedText.i.load();
    FfmpegTools.disabled = true;
    tmp = Directory.systemTemp.createTempSync('laqta_contrast');
    Store.i.rootOverride = tmp.path;
    Store.i.packs.clear();
    await Store.i.init();
    DownloadLog.i.resetForTests();
    await DownloadLog.i.init(Store.i.root);
    DownloadLog.i.entries.clear();
  });

  Future<void> check(WidgetTester tester, String name, Widget Function() build) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final bad = await runBoth(tester, name, build);
    await tester.binding.setSurfaceSize(null);
    expect(bad, isEmpty, reason: bad.join('\n'));
  }

  testWidgets('الإنشاء', skip: true, (tester) async {
    await check(tester, 'create', () => const PickScreen());
  });

  testWidgets('الإعدادات', (tester) async {
    await check(tester, 'settings', () => const SettingsScreen());
  });

  testWidgets('سجل التحميلات', (tester) async {
    await check(tester, 'log', () => const DownloadLogScreen());
  });

  testWidgets('النص الثابت', skip: true, (tester) async {
    await check(tester, 'fixed-text', () => const FixedTextScreen());
  });

  testWidgets('الوصف والحقوق', skip: true, (tester) async {
    await check(tester, 'info', () => const InfoScreen());
  });

  testWidgets('الحزمة', skip: true, (tester) async {
    late Pack pack;
    await tester.runAsync(() async {
      pack = await Store.i.createPack('حزمة');
      final png = File('test/fixtures/photo.png').readAsBytesSync();
      for (var i = 0; i < 3; i++) {
        final st = Sticker(id: 'c$i', webp: 'c$i.webp', description: 'قطة $i');
        pack.stickers.add(st);
        File('${Store.i.packDir(pack).path}/${st.id}.webp').writeAsBytesSync(png);
      }
      await Store.i.save();
    });
    await check(tester, 'pack', () => PackScreen(packId: pack.id));
  });

  test('دالة التباين صح', () {
    expect(ratio(const Color(0xFF000000), const Color(0xFFFFFFFF)), closeTo(21, 0.1));
    expect(ratio(const Color(0xFFFFFFFF), const Color(0xFFFFFFFF)), closeTo(1, 0.01));
  });
}

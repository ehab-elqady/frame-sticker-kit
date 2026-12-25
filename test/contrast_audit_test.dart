import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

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
import 'package:laqta/screens/editor_screen.dart';
import 'package:laqta/screens/pick_screen.dart';
import 'package:laqta/screens/save_sheet.dart';
import 'package:laqta/screens/sticker_text_screen.dart';
import 'package:laqta/screens/settings_screen.dart';
import 'package:laqta/store.dart';
import 'package:laqta/theme.dart';
import 'package:laqta/widgets/sticker_preview.dart';
import 'package:laqta/widgets/sticker_result.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// تدقيق تباين **بال بكسل المرسوم**: بنصوّر الشاشة فعليًا، وبناخد لكل نص
/// لون الحبر من الستايل ولون الخلفية من **أغلب بكسل حوالين حدود النص** في
/// الصورة نفسها. الطريقة دي مش بتتأثر بترتيب الودجت ولا بخلفيات شفافة.
double _lum(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double ratio(Color a, Color b) {
  final l1 = _lum(a), l2 = _lum(b);
  return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
}

class Pix {
  Pix(this.bytes, this.w, this.h, this.scale);
  final ByteData bytes;
  final int w, h;
  final double scale;

  Color at(int x, int y) {
    final cx = x.clamp(0, w - 1), cy = y.clamp(0, h - 1);
    final i = (cy * w + cx) * 4;
    return Color.fromARGB(bytes.getUint8(i + 3), bytes.getUint8(i), bytes.getUint8(i + 1),
        bytes.getUint8(i + 2));
  }

  /// لون الخلفية = **أكتر لون متكرر جوه مستطيل النص** — الحبر أقلية،
  /// فاللون الغالب هو الخلفية. الطريقة دي مش بتعتمد على ترتيب الودجت.
  /// ٤ أركان المستطيل الموسّع — تقدير بديل للخلفية.
  List<Color> corners(Rect r) {
    final pad = 2 * scale;
    final l = (r.left * scale - pad).round().clamp(0, w - 1);
    final t = (r.top * scale - pad).round().clamp(0, h - 1);
    final rr = (r.right * scale + pad).round().clamp(0, w - 1);
    final b = (r.bottom * scale + pad).round().clamp(0, h - 1);
    return [at(l, t), at(rr, t), at(l, b), at(rr, b)];
  }

  Color bgInside(Rect r, Color ink) {
    if (!r.isFinite || r.width <= 0 || r.height <= 0) return const Color(0xFFFFFFFF);
    final counts = <int, int>{};
    final pad = 3 * scale;
    final l = (r.left * scale - pad).round().clamp(0, w - 1);
    final t = (r.top * scale - pad).round().clamp(0, h - 1);
    final rr = (r.right * scale + pad).round().clamp(0, w - 1);
    final b = (r.bottom * scale + pad).round().clamp(0, h - 1);
    for (var y = t; y <= b; y += 2) {
      for (var x = l; x <= rr; x += 2) {
        final c = at(x, y);
        if (c.alpha < 250) continue;
        final d = (c.r - ink.r).abs() + (c.g - ink.g).abs() + (c.b - ink.b).abs();
        if (d < 0.35) continue; // حواف الحبر
        final k = c.toARGB32();
        counts[k] = (counts[k] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) return const Color(0xFFFFFFFF);
    final best = counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    // نص صغير بحروف كثيفة: الحواف بتغلب اللون الحقيقي. لو الغالب أقل من ٣٥٪
    // بناخد اللون الأبعد عن الحبر (ده الخلفية الفعلية).
    final total = counts.values.fold<int>(0, (a, b) => a + b);
    if (counts[best]! / total < 0.35) {
      var far = Color(best);
      var bestD = -1.0;
      for (final k in counts.keys) {
        final c = Color(k);
        final d = (c.r - ink.r).abs() + (c.g - ink.g).abs() + (c.b - ink.b).abs();
        if (d > bestD) {
          bestD = d;
          far = c;
        }
      }
      return far;
    }
    return Color(best);
  }
}

List<String> auditPixels(Pix pix, List<({Rect rect, Color color, double size, bool bold, String text})> items,
    String screen) {
  final bad = <String>[];
  for (final it in items) {
    if (it.text.trim().isEmpty) continue; // رموز/مسافات مش نص مقروء
    // بنجرّب كذا تقدير للخلفية (الغالب + الأركان). لو أي واحد منها بيعدّي،
    // يبقى النص مش مختفي — المشكلة كانت في تقدير الخلفية مش في التصميم.
    final cands = <Color>[
      pix.bgInside(it.rect, it.color),
      ...pix.corners(it.rect),
    ];
    final large = it.size >= 24 || (it.bold && it.size >= 19);
    final need = large ? 3.0 : 4.5;
    var r = 0.0;
    var bg = cands.first;
    for (final c in cands) {
      final rc = ratio(it.color, c);
      if (rc > r) {
        r = rc;
        bg = c;
      }
    }
    if (r < need) {
      final t = it.text.trim();
      bad.add('$screen · «${t.length > 22 ? '${t.substring(0, 22)}…' : t}» '
          '${it.color.toARGB32().toRadixString(16)} على ${bg.toARGB32().toRadixString(16)} = '
          '${r.toStringAsFixed(2)}:1 (المطلوب $need)');
    }
  }
  return bad;
}

/// بترجع (المخالفات، عدد النصوص اللي اتقاست). العدد مهم: شاشة ما رسمتش
/// نصوص بتبقى «ناجحة» وهي فاضية — ودي نتيجة كدابة.
Future<({List<String> bad, int texts})> auditScreen(
    WidgetTester tester, String name, Widget Function() build, Brightness b) async {
  final key = GlobalKey();
  await tester.pumpWidget(RepaintBoundary(
    key: key,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(b),
      home: Directionality(textDirection: TextDirection.rtl, child: build()),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 150));

  final items = <({Rect rect, Color color, double size, bool bold, String text})>[];
  for (final el in find.byType(RichText).evaluate()) {
    final rp = el.renderObject as RenderParagraph;
    final span = rp.text as TextSpan;
    final color = span.style?.color;
    if (color == null) continue;
    final box = rp as RenderBox;
    final origin = box.localToGlobal(Offset.zero);
    items.add((
      rect: origin & box.size,
      color: color,
      size: span.style?.fontSize ?? 14,
      bold: (span.style?.fontWeight ?? FontWeight.w400).index >= FontWeight.w700.index,
      text: span.text ?? '',
    ));
  }

  late Pix pix;
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 2);
    final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    pix = Pix(data!, img.width, img.height, 2);
  });
  final bad = auditPixels(pix, items, '$name-${b == Brightness.light ? 'light' : 'dark'}');
  return (bad: bad, texts: items.length);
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

  Future<void> checkOne(WidgetTester tester, String name, Widget Function() build, Brightness b,
      {int minTexts = 6}) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final r = await auditScreen(tester, name, build, b);
    await tester.binding.setSurfaceSize(null);
    expect(r.texts, greaterThanOrEqualTo(minTexts),
        reason: '$name-$b: الشاشة رسمت ${r.texts} نص بس — التدقيق مش شايف الشاشة');
    expect(r.bad, isEmpty, reason: r.bad.join('\n'));
  }

  for (final b in [Brightness.light, Brightness.dark]) {
    final mode = b == Brightness.light ? 'light' : 'dark';

    testWidgets('الإنشاء $mode', (tester) async {
      await checkOne(tester, 'create', () => const PickScreen(), b);
    });

    testWidgets('الإعدادات $mode', (tester) async {
      await checkOne(tester, 'settings', () => const SettingsScreen(), b);
    });

    testWidgets('سجل التحميلات $mode', (tester) async {
      await checkOne(tester, 'log', () => const DownloadLogScreen(), b);
    });

    testWidgets('النص الثابت $mode', (tester) async {
      await checkOne(tester, 'fixed-text', () => const FixedTextScreen(), b);
    });

    testWidgets('الوصف والحقوق $mode', (tester) async {
      await checkOne(tester, 'info', () => const InfoScreen(), b);
    });

    testWidgets('الحزمة $mode', (tester) async {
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
      await checkOne(tester, 'pack', () => PackScreen(packId: pack.id), b);
    });
  }

  // ——— الشاشات الباقية: المحرر، شاشة النص، الورقة، النتيجة، المعاينة ———

  for (final b in [Brightness.light, Brightness.dark]) {
    final mode = b == Brightness.light ? 'light' : 'dark';

    testWidgets('المحرر (صورة) $mode', (tester) async {
      late String img;
      await tester.runAsync(() async {
        img = '${tmp.path}/photo.png';
        File('test/fixtures/photo.png').copySync(img);
      });
      await checkOne(tester, 'editor', () => EditorScreen(imagePath: img), b);
    });

    testWidgets('شاشة نص الستيكر $mode', (tester) async {
      late String pid;
      await tester.runAsync(() async {
        final pack = await Store.i.createPack('حزمة');
        final st = Sticker(id: 't1', webp: 't1.webp', description: 'قطة');
        pack.stickers.add(st);
        File('${Store.i.packDir(pack).path}/t1.webp')
            .writeAsBytesSync(File('test/fixtures/photo.png').readAsBytesSync());
        await Store.i.save();
        pid = pack.id;
      });
      await checkOne(
          tester, 'sticker-text', () => StickerTextScreen(packId: pid, stickerId: 't1'), b);
    });

    testWidgets('ورقة الحفظ $mode', (tester) async {
      late String webp;
      await tester.runAsync(() async {
        webp = '${tmp.path}/sticker.webp';
        File('test/fixtures/photo.png').copySync(webp);
      });
      await checkOne(
          tester,
          'save-sheet',
          () => Scaffold(
              body: SaveSheet(
                  webpPath: webp,
                  opusPath: null,
                  durationMs: 1200,
                  onSaved: (_) {},
                  onCancel: () {})),
          b,
          minTexts: 4);
    });

    testWidgets('شاشة النتيجة $mode', (tester) async {
      late String webp;
      await tester.runAsync(() async {
        webp = '${tmp.path}/sticker2.webp';
        File('test/fixtures/photo.png').copySync(webp);
      });
      await checkOne(
          tester,
          'result',
          () => Scaffold(
              body: StickerResultView(
                  webpPath: webp,
                  framePath: webp,
                  opusPath: null,
                  durationMs: 1200,
                  note: 'ملاحظة تجريبية',
                  onAddToWhatsApp: () {},
                  onNewPack: () {},
                  onBackToEdit: () {})),
          b);
    });

    testWidgets('معاينة الستيكر $mode', (tester) async {
      late String webp;
      await tester.runAsync(() async {
        webp = '${tmp.path}/sticker3.webp';
        File('test/fixtures/photo.png').copySync(webp);
      });
      await checkOne(
          tester, 'preview', () => Center(child: StickerPreview(webpPath: webp)), b,
          minTexts: 2);
    });
  }

  test('دالة التباين صح', () {
    expect(ratio(const Color(0xFF000000), const Color(0xFFFFFFFF)), closeTo(21, 0.1));
    expect(ratio(const Color(0xFFFFFFFF), const Color(0xFFFFFFFF)), closeTo(1, 0.01));
  });
}

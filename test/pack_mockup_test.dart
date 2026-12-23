import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/theme.dart';

/// موك أب «حزم جاهزة» جوّه شاشة الحزم — فاتح وغامق، صورة واحدة.
Future<void> _fonts() async {
  final ar = File('test/fonts/NotoSansArabic-Regular.ttf').readAsBytesSync();
  final la = File('test/fonts/DejaVuSans.ttf').readAsBytesSync();
  await (FontLoader('NotoArabic')..addFont(Future.value(ByteData.view(ar.buffer)))).load();
  await (FontLoader('DejaVuSans')..addFont(Future.value(ByteData.view(la.buffer)))).load();
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/sandbox/sdk/flutter';
  final ic = '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (File(ic).existsSync()) {
    final b = File(ic).readAsBytesSync();
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(b.buffer)))).load();
  }
}

ThemeData _theme(Brightness b) {
  final base = buildTheme(b);
  const fam = TextStyle(fontFamily: 'NotoArabic', fontFamilyFallback: ['DejaVuSans']);
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'NotoArabic', fontFamilyFallback: ['DejaVuSans']),
  );
}

Widget _mock(Pal p) {
  Widget packRow(String name, String sub, bool ready) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: p.surface2,
              borderRadius: BorderRadius.circular(14),
              border: ready ? Border.all(color: p.accent, width: 2) : null,
            ),
            child: Icon(ready ? Icons.auto_awesome : Icons.image_outlined,
                size: 22, color: ready ? p.accent : p.muted),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.text)),
              const SizedBox(height: 3),
              Text(sub, style: TextStyle(fontSize: 11.5, color: p.muted)),
            ]),
          ),
          if (ready)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(color: p.pill, borderRadius: BorderRadius.circular(999)),
              child: Text('إضافة', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.onPill)),
            )
          else
            Icon(Icons.chevron_left, color: p.muted),
        ]),
      );

  Widget readyCard(String emoji, String name) => Container(
        width: 108,
        margin: const EdgeInsets.only(left: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.line),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.emoji_emotions_outlined, size: 26, color: p.accent),
          ),
          const SizedBox(height: 8),
          Text(name, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.text)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 5),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: p.pill, borderRadius: BorderRadius.circular(999)),
            child: Text('إضافة', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: p.onPill)),
          ),
        ]),
      );

  return Material(
    color: p.bg,
    child: Container(
    color: p.bg,
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(Icons.arrow_forward_ios, size: 16, color: p.text),
        const Spacer(),
        Text('الحزم', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.text)),
      ]),
      const SizedBox(height: 18),
      Text('حزمي', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.muted)),
      const SizedBox(height: 8),
      packRow('ميمز الشغل', '12 ستيكر · إصدار 3', false),
      packRow('تفاعلات', '8 ستيكر · إصدار 1', false),
      const SizedBox(height: 14),
      Row(children: [
        Text('حزم جاهزة', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.muted)),
        const Spacer(),
        Text('اسحب ←', style: TextStyle(fontSize: 11, color: p.muted)),
      ]),
      const SizedBox(height: 8),
      SizedBox(
        height: 148,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          readyCard('😂', 'ميمز'),
          readyCard('❤️', 'تفاعلات'),
          readyCard('🐱', 'قطط'),
          readyCard('⚽', 'كورة'),
        ]),
      ),
      const Spacer(),
      Text('الحزمة الجاهزة بعد الإضافة بتتعامل زي أي حزمة: تعدّل وتمسح.',
          style: TextStyle(fontSize: 11, color: p.muted)),
    ]),
    ),
  );
}

void main() {
  testWidgets('موك أب الحزم الجاهزة', (tester) async {
    await _fonts();
    await tester.binding.setSurfaceSize(const Size(390, 700));
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(key: key, child: _mock(Pal.light)),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/tmp/packs-light.png').writeAsBytesSync(d!.buffer.asUint8List());
    });

    final key2 = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.dark),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(key: key2, child: _mock(Pal.darkPal)),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() async {
      final b = key2.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/tmp/packs-dark.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
    await tester.binding.setSurfaceSize(null);
  });
}

import 'dart:async';

import 'package:flutter/material.dart';

import 'error_log.dart';
import 'share_intent.dart';
import 'screens/home_screen.dart';
import 'store.dart';
import 'theme.dart';
import 'wa.dart';

const appVersion = 'build 11';

void main() {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    // أي خطأ بيوصل هنا بيتسجل، وأي شاشة بتفشل بتعرض نص الخطأ بدل السودا.
    FlutterError.onError = (details) {
      ErrorLog.record(details.exception, details.stack, where: 'FlutterError');
      FlutterError.presentError(details);
    };
    ErrorWidget.builder = (details) => _ErrorBox(details);

    await Store.i.init();
    await ErrorLog.init(Store.i.root);
    await WhatsApp.setRoot(Store.i.root.path);
    ShareIntent.init();
    runApp(const LaqtaApp());
  }, (error, stack) {
    ErrorLog.record(error, stack, where: 'runZonedGuarded');
  });
}

/// بديل الشاشة السودا: نص الخطأ + أول ٥ سطور من الـstack.
class _ErrorBox extends StatelessWidget {
  const _ErrorBox(this.details);
  final FlutterErrorDetails details;

  @override
  Widget build(BuildContext context) {
    final stack = (details.stack?.toString() ?? '').split('\n').take(5).join('\n');
    return Material(
      color: T.beige,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('حصل خطأ في الشاشة دي',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: T.red)),
                const SizedBox(height: 8),
                Expanded(
                  child: SingleChildScrollView(
                    child: SelectableText(
                      '${details.exception}\n\n$stack',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontSize: 12, height: 1.35, color: T.ink),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 48,
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () {},
                    style: TextButton.styleFrom(
                      backgroundColor: T.beigeDeep,
                      foregroundColor: T.ink,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('اتنسخ التفاصيل من «آخر الأخطاء»'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LaqtaApp extends StatelessWidget {
  const LaqtaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'لقطة',
      debugShowCheckedModeBanner: false,
      theme: T.theme(),
      locale: const Locale('ar'),
      builder: (ctx, child) => Material(
        color: T.ink,
        child: Directionality(textDirection: TextDirection.rtl, child: child ?? const SizedBox()),
      ),
      home: const HomeScreen(),
    );
  }
}

import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'ads.dart';
import 'app_info.dart';
import 'app_settings.dart';
import 'download_log.dart';
import 'media_cache.dart';
import 'error_log.dart';
import 'fixed_text.dart';
import 'ffmpeg_tools.dart';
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

    // الويب: مفيش ffmpeg أصلي — التصدير بيتقفل والشاشات بتشتغل عادي.
    FfmpegTools.disabled = kIsWeb;

    // كل خطوة معزولة: فشل واحدة مش بيمنع التطبيق يفتح (مفيش شاشة بيضا).
    Future<void> step(String where, Future<void> Function() run) async {
      try {
        await run();
      } catch (e, s) {
        ErrorLog.record(e, s, where: where);
      }
    }

    await step('Store.init', Store.i.init);
    await step('AppSettings.load', AppSettings.i.load);
    await step('FixedText.load', FixedText.i.load);
    await step('AppInfo.load', AppInfo.i.load);
    if (!Store.i.onWeb) {
      await step('ErrorLog.init', () => ErrorLog.init(Store.i.root));
      await step('DownloadLog.init', () => DownloadLog.i.init(Store.i.root));
      await step('MediaCache.init', () async {
        MediaCache.i.init(Store.i.root);
        // بند ١١: مسح تلقائي — أي كاش أقدم من ٧ أيام بيتشال عند الفتح.
        MediaCache.i.purge();
      });
      await step('WhatsApp.setRoot', () async => WhatsApp.setRoot(Store.i.root.path));
    }
    await step('ShareIntent.init', () async => ShareIntent.init());
    runApp(const LaqtaApp());

    // الإعلانات **بعد** أول إطار، ومش في طريق فتح التطبيق:
    // SDK الإعلانات بيعمل تهيئة أصلية، ولو أي حاجة فيها فشلت مش هتمنع السبلاش.
    // (2026-12-24: نسخة ١.٠.١٨ كانت بتكراش قبل السبلاش — الإعلانات مش هتوقف الفتح تاني.)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(Future<void>(() async {
        try {
          await Ads.init();
        } catch (e, s2) {
          ErrorLog.record(e, s2, where: 'Ads.init(post-frame)');
        }
      }));
    });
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
                // كان T.red (أصفر #FFD84D) على T.beige = 1.29 — العنوان كان مش
                // ظاهر في شاشة الخطأ نفسها. #B3261E على beige = 6.11.
                const Text('حصل خطأ في الشاشة دي',
                    style: TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFFB3261E))),
                const SizedBox(height: 8),
                Expanded(
                  child: SingleChildScrollView(
                    child: SelectableText(
                      '${details.exception}\n\n$stack',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontSize: 13, height: 1.35, color: T.ink),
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
    return AnimatedBuilder(
      animation: AppSettings.i,
      builder: (context, _) {
        final ar = AppSettings.i.isArabic;
        return MaterialApp(
          title: 'لقطة',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: AppSettings.i.mode,
          locale: Locale(ar ? 'ar' : 'en'),
          // الاتجاه بيتقلب مع اللغة، والألوان من الثيم (فاتح/غامق).
          builder: (ctx, child) => Material(
            color: Theme.of(ctx).scaffoldBackgroundColor,
            child: Directionality(
              textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
              child: child ?? const SizedBox(),
            ),
          ),
          home: const HomeScreen(),
        );
      },
    );
  }
}

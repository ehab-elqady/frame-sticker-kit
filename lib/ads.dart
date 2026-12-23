import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'error_log.dart';
import 'rewarded_gate.dart';

/// وحدة الاختبار الرسمية من جوجل (rewarded Android).
/// مفيش حساب AdMob حقيقي في التطبيق — الحساب والوحدات الحقيقية بإيد إيهاب.
const testRewardedAndroidUnit = 'ca-app-pub-3940256099942544/5224354917';

/// نفس الـapp id بتاع الاختبار، لازم يتحط في AndroidManifest.xml كـmeta-data.
const testAdMobAppId = 'ca-app-pub-3940256099942544~3347511713';

/// الغلاف الحقيقي حوالين google_mobile_ads.
class RewardedAdsPresenter implements AdPresenter {
  RewardedAd? _ad;
  Future<bool>? _loading;
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      await MobileAds.instance.initialize();
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'Ads.init');
    }
    // تحميل مسبق من أول ما التطبيق يفتح.
    unawaited(ensureReady(const Duration(seconds: 12)));
  }

  @override
  Future<bool> ensureReady(Duration timeout) async {
    if (_ad != null) return true;
    final pending = _loading ??= _load();
    bool ready;
    try {
      ready = await pending.timeout(timeout, onTimeout: () => false);
    } catch (_) {
      ready = false;
    }
    if (!ready) {
      // التحميل ممكن يكون لسه شغال في الخلفية — منقفلش الباب، بس منرجعش وعد كدب.
      _loading = null;
    }
    return ready;
  }

  Future<bool> _load() async {
    final done = Completer<bool>();
    try {
      await RewardedAd.load(
        adUnitId: testRewardedAndroidUnit,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            _ad = ad;
            if (!done.isCompleted) done.complete(true);
          },
          onAdFailedToLoad: (err) {
            ErrorLog.record(err, null, where: 'Ads.load');
            if (!done.isCompleted) done.complete(false);
          },
        ),
      );
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'Ads.load');
      if (!done.isCompleted) done.complete(false);
    }
    return done.future;
  }

  @override
  Future<bool> show() async {
    final ad = _ad;
    if (ad == null) return false;
    _ad = null;
    final done = Completer<bool>();
    var rewarded = false;
    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        if (!done.isCompleted) done.complete(rewarded);
      },
      onAdFailedToShowFullScreenContent: (a, err) {
        ErrorLog.record(err, null, where: 'Ads.show');
        a.dispose();
        if (!done.isCompleted) done.complete(false);
      },
    );
    try {
      await ad.show(onUserEarnedReward: (a, reward) {
        rewarded = true;
      });
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'Ads.show');
      ad.dispose();
      if (!done.isCompleted) done.complete(false);
    }
    return done.future;
  }
}

/// مكان واحد للبوابة اللي كل الشاشات بتنادي عليها.
class Ads {
  /// مفتاح الإعلانات: لو اتقفل، التطبيق بيفتح عادي وكل العمليات بتعدّي بلا إعلان.
  /// (مفيد لو SDK الإعلانات نفسه سبب مشكلة عند الفتح.)
  static const bool enabled = true;

  static RewardedGate gate = RewardedGate(const NoAdPresenter());
  static RewardedAdsPresenter? presenter;

  static Future<void> init() async {
    if (!enabled) return; // الإعلانات مقفولة بالكود
    if (kIsWeb) return; // مفيش إعلانات على الويب
    if (!Platform.isAndroid && !Platform.isIOS) return;
    final p = RewardedAdsPresenter();
    presenter = p;
    gate = RewardedGate(p);
    await p.init();
  }
}

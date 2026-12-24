import 'rewarded_gate.dart';

/// مكان واحد للبوابة اللي كل الشاشات بتنادي عليها.
///
/// الإعلانات مش متضمّنة في النسخة دي. السبب مقاس: `google_mobile_ads` بيضيف
/// `com.google.android.gms.ads.MobileAdsInitProvider` كـContentProvider في
/// الـmanifest، وأندرويد بينشئه قبل أي Activity وقبل محرّك Flutter — يعني قبل
/// السبلاش. أي رمي جواه بيوقّع التطبيق قبل ما أي كود Dart يشتغل، وtry/catch
/// في Dart مايقدرش يلمسه.
///
/// البوابة فاضلة مكانها: كل الشاشات بتنادي على [gate] زي ما هي، والنتيجة
/// دايمًا "مفيش إعلان" فالعمليات بتعدّي كاملة من غير إعلان.
class Ads {
  /// الإعلانات مقفولة. لما ترجع، بتترجع بخطة: keep rules للـR8، وinit بعد
  /// أول إطار، واختبار على جهاز قبل أي تسليم.
  static const bool enabled = false;

  static RewardedGate gate = RewardedGate(const NoAdPresenter());

  static Future<void> init() async {}
}

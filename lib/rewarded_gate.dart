import 'dart:async';

import 'error_log.dart';

/// إزاي العملية خلصت بالنسبة للإعلان.
enum AdGateOutcome {
  /// الإعلان اتشاف لآخره والمستخدم خد المكافأة.
  rewarded,

  /// المستخدم قفل الإعلان قبل ما يخلص — العملية ما اتعملتش.
  closedEarly,

  /// مفيش إعلان جاهز (ولا فشل تحميل) — العملية بتكمل من غير إعلان وبتتسجل.
  noAd,
}

class AdGateResult {
  const AdGateResult(this.outcome, {this.waitedMs = 0});

  final AdGateOutcome outcome;
  final int waitedMs;

  /// العملية مسموحة إلا لو المستخدم قفل الإعلان بنفسه.
  bool get allowed => outcome != AdGateOutcome.closedEarly;

  /// سبب واضح يتقال للمستخدم.
  String get reason => switch (outcome) {
        AdGateOutcome.rewarded => 'الإعلان اتشاف كامل',
        AdGateOutcome.closedEarly =>
          'قفلت الإعلان قبل ما يخلص — العملية ما اتعملتش. جرّب تاني.',
        AdGateOutcome.noAd =>
          'مفيش إعلان جاهز دلوقتي — العملية اتعملت من غير إعلان.',
      };
}

/// اللي بيتكلم مع SDK الإعلانات. الاختبارات بتحط بديل مكانه.
abstract class AdPresenter {
  /// بيضمن إن فيه إعلان جاهز، ومستني لحد [timeout] بس. بيرجع true لو جاهز.
  Future<bool> ensureReady(Duration timeout);

  /// بيعرض إعلان واحد. true = المستخدم خد المكافأة، false = قفل قبل كده.
  Future<bool> show();
}

/// مفيش إعلانات: مستخدم الويب أو الاختبارات.
class NoAdPresenter implements AdPresenter {
  const NoAdPresenter();

  @override
  Future<bool> ensureReady(Duration timeout) async => false;

  @override
  Future<bool> show() async => false;
}

/// بوابة الإعلان المكافئ: إعلان واحد لكل عملية، ودوس مرتين = إعلان واحد.
class RewardedGate {
  RewardedGate(this.presenter, {this.timeout = const Duration(seconds: 12)});

  /// ١٢ ثانية: جوه المدى المطلوب (١٠–١٥) ومش بيخلي المستخدم يستنى كتير.
  final Duration timeout;
  final AdPresenter presenter;

  Future<AdGateResult>? _inFlight;

  /// [operation] اسم العملية اللي بيتسجل في اللوج لو الإعلان فشل.
  Future<AdGateResult> run(String operation) {
    // دوس مرتين على نفس الزرار: نفس الإعلان ونفس النتيجة، مش إعلان تاني.
    final running = _inFlight;
    if (running != null) return running;
    final f = _run(operation);
    _inFlight = f;
    return f;
  }

  bool get busy => _inFlight != null;

  Future<AdGateResult> _run(String operation) async {
    final sw = Stopwatch()..start();
    try {
      final ready = await presenter.ensureReady(timeout);
      if (!ready) {
        ErrorLog.record('الإعلان مش جاهز بعد ${timeout.inSeconds} ثانية',
            null, where: 'RewardedGate($operation)');
        return AdGateResult(AdGateOutcome.noAd, waitedMs: sw.elapsedMilliseconds);
      }
      final rewarded = await presenter.show();
      if (!rewarded) {
        return AdGateResult(AdGateOutcome.closedEarly,
            waitedMs: sw.elapsedMilliseconds);
      }
      // نجهّز إعلان العملية الجاية في الخلفية — من غير ما نستنى.
      unawaited(presenter.ensureReady(timeout));
      return AdGateResult(AdGateOutcome.rewarded,
          waitedMs: sw.elapsedMilliseconds);
    } catch (e, st) {
      // أي عطل في SDK الإعلانات مش بيمنع المستخدم من شغله.
      ErrorLog.record(e, st, where: 'RewardedGate($operation)');
      return AdGateResult(AdGateOutcome.noAd, waitedMs: sw.elapsedMilliseconds);
    } finally {
      _inFlight = null;
    }
  }
}

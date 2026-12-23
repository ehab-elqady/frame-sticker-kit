import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/rewarded_gate.dart';

/// بديل SDK الإعلانات: بيتحكم فيه الاختبار.
class FakePresenter implements AdPresenter {
  FakePresenter({this.ready = true, this.rewarded = true, this.loadDelay});

  bool ready;
  bool rewarded;
  Duration? loadDelay;

  int readyCalls = 0;
  int showCalls = 0;
  final List<String> events = [];

  @override
  Future<bool> ensureReady(Duration timeout) async {
    readyCalls++;
    events.add('ready$readyCalls');
    if (loadDelay != null) await Future<void>.delayed(loadDelay!);
    return ready;
  }

  @override
  Future<bool> show() async {
    showCalls++;
    events.add('show$showCalls');
    return rewarded;
  }
}

void main() {
  test('إعلان جاهز ومتشاف كامل: العملية بتعدّي', () async {
    final p = FakePresenter(ready: true, rewarded: true);
    final gate = RewardedGate(p);
    final r = await gate.run('حفظ');
    expect(r.outcome, AdGateOutcome.rewarded);
    expect(r.allowed, isTrue);
    expect(p.showCalls, 1);
    // بعد الإعلان بيجهّز واحد للعملية الجاية.
    await Future<void>.delayed(Duration.zero);
    expect(p.readyCalls, 2);
  });

  test('مفيش إعلان بعد المهلة: العملية بتعدّي من غير إعلان', () async {
    final p = FakePresenter(ready: false);
    final gate = RewardedGate(p, timeout: const Duration(milliseconds: 60));
    final sw = Stopwatch()..start();
    final r = await gate.run('حفظ');
    sw.stop();
    expect(r.outcome, AdGateOutcome.noAd);
    expect(r.allowed, isTrue, reason: 'فشل الإعلان مش بيمنع المستخدم');
    expect(r.reason, contains('من غير إعلان'));
    expect(p.showCalls, 0);
    // المهلة ١٢ ثانية في التطبيق الحقيقي، والاختبار بيستنى ٦٠ مللي بس.
    expect(sw.elapsedMilliseconds, lessThan(1000));
  });

  test('قفل الإعلان بدري: العملية ما بتتعملش وليه سبب واضح', () async {
    final p = FakePresenter(ready: true, rewarded: false);
    final gate = RewardedGate(p);
    final r = await gate.run('حذف');
    expect(r.outcome, AdGateOutcome.closedEarly);
    expect(r.allowed, isFalse);
    expect(r.reason, contains('قفلت الإعلان'));
    expect(p.showCalls, 1);
  });

  test('دوس مرتين: إعلان واحد بس ونفس النتيجة للاتنين', () async {
    final p = FakePresenter(ready: true, rewarded: true);
    final gate = RewardedGate(p);
    final a = gate.run('حفظ');
    final b = gate.run('حفظ');
    final results = await Future.wait([a, b]);
    expect(p.showCalls, 1, reason: 'دوس مرتين مش معناه إعلانين');
    expect(identical(results[0], results[1]), isTrue);
    expect(results[0].outcome, AdGateOutcome.rewarded);
    expect(gate.busy, isFalse);
  });

  test('عمليتين ورا بعض: إعلان لكل عملية، واحد في المرة', () async {
    final p = FakePresenter(ready: true, rewarded: true);
    final gate = RewardedGate(p);
    await gate.run('حفظ');
    expect(gate.busy, isFalse);
    await gate.run('حذف');
    expect(p.showCalls, 2);
    expect(p.events.where((e) => e.startsWith('show')).length, 2);
  });

  test('SDK بيرمي استثناء: العملية بتعدّي وبتتسجل', () async {
    final gate = RewardedGate(_ThrowingPresenter());
    final r = await gate.run('حفظ');
    expect(r.outcome, AdGateOutcome.noAd);
    expect(r.allowed, isTrue);
  });

  test('بدون إعلانات (الويب/الاختبارات): تعدّي فورًا', () async {
    final gate = RewardedGate(const NoAdPresenter());
    final r = await gate.run('حفظ');
    expect(r.outcome, AdGateOutcome.noAd);
    expect(r.allowed, isTrue);
  });
}

class _ThrowingPresenter implements AdPresenter {
  @override
  Future<bool> ensureReady(Duration timeout) async =>
      throw StateError('ads sdk مش متاح');

  @override
  Future<bool> show() async => throw StateError('مش المفروض نوصل هنا');
}

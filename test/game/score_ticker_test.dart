import 'package:chromatile/game/score_ticker.dart';
import 'package:chromatile/theme/motion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ScoreTicker (§4.5 count-up)', () {
    void run(ScoreTicker t, int ms) {
      for (var i = 0; i < ms; i++) {
        t.update(0.001);
      }
    }

    test('waits for its delay, then counts up over min(600, 120 + Δ/4)', () {
      final t = ScoreTicker(0)..countTo(400, delay: Motion.drop);
      expect(Motion.countUpFor(400), const Duration(milliseconds: 220));
      run(t, 120);
      expect(t.value, 0);
      run(t, 60);
      expect(t.value, inExclusiveRange(0, 400));
      // easeOutCubic: well past half way at a quarter of the time.
      expect(t.value, greaterThan(200));
      run(t, 161);
      expect(t.value, 400);
      expect(t.counting, isFalse);
    });

    test('changed digits tick with a tiny vertical scale', () {
      final t = ScoreTicker(95)..countTo(105);
      run(t, 5);
      expect(t.value, isNot(95));
      expect(t.digitScaleY(0), greaterThan(1));
      expect(t.digitScaleY(0), lessThanOrEqualTo(1 + ScoreTicker.tickAmount));
      run(t, 400);
      expect(t.value, 105);
      expect(t.digitScaleY(0), 1);
      expect(t.digitScaleY(2), 1);
    });

    test('a new target continues from the value shown; jump resets', () {
      final t = ScoreTicker(0)..countTo(1000);
      run(t, 50);
      final mid = t.value;
      t.countTo(2000);
      run(t, 1);
      expect(t.value, greaterThanOrEqualTo(mid));
      run(t, 700);
      expect(t.value, 2000);
      var notified = 0;
      t
        ..addListener(() => notified++)
        ..jump(0);
      expect(t.value, 0);
      expect(notified, 1);
    });

    test(
      'update(0) mid count-up notifies no one (Flame calls it in build)',
      () {
        final t = ScoreTicker(95)..countTo(105);
        run(t, 5); // counting, digits ticking
        var notified = 0;
        t
          ..addListener(() => notified++)
          ..update(0);
        expect(notified, 0);
        t.update(0.001);
        expect(notified, 1);
      },
    );
  });
}

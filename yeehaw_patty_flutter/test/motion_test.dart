import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:yeehaw_patty/game/components/target.dart';
import 'package:yeehaw_patty/game/motion.dart';

void main() {
  tearDown(() => MotionPrefs.reduced = false);

  test('a kicked spring settles back to rest, even on slow frames', () {
    final s = Spring(stiffness: 320, damping: 18)..impulse(400);
    for (var i = 0; i < 20; i++) {
      s.update(0.1); // 10 FPS hitches must not explode it
    }
    expect(s.value.abs(), lessThan(0.01));
  });

  test('motion is frame-rate independent', () {
    double run(double dt) {
      final s = Spring()..impulse(50);
      for (var t = 0.0; t < 0.5; t += dt) {
        s.update(dt);
      }
      return s.value;
    }

    expect(run(1 / 30), closeTo(run(1 / 120), 0.5));
    expect(decay60(0.9, 1 / 30), closeTo(0.9 * 0.9, 1e-9));
  });

  test('burger gaits keep squash and tilt subtle for the detailed art', () {
    for (final kind in TargetKind.values) {
      for (var a = 0.0; a < 6; a += 0.01) {
        final g = roadGait(kind, a, 0.37, 1.05, 1);
        expect(g.stretch, inInclusiveRange(0.93, 1.07), reason: '$kind');
        expect(g.tilt.abs(), lessThan(0.12), reason: '$kind');
        expect(g.lift, inInclusiveRange(0, 15), reason: '$kind');
      }
    }
  });

  test('each burger type moves differently', () {
    double peak(TargetKind k) => List.generate(
      300,
      (i) => roadGait(k, i / 100, 0, 1, 1).lift,
    ).reduce(math.max);
    expect(peak(TargetKind.doubleBacon), greaterThan(peak(TargetKind.classic)));
    expect(peak(TargetKind.miniSlider), lessThan(peak(TargetKind.classic)));
  });

  test('Reduced Motion tones gaits down', () {
    final full = roadGait(TargetKind.classic, 0.2, 0, 1, 1).lift;
    MotionPrefs.reduced = true;
    final calm = roadGait(TargetKind.classic, 0.2, 0, 1, 1).lift;
    expect(calm, closeTo(full * 0.25, 1e-9));
  });

  test("Linda's walk cycle follows distance, so her legs never skate", () {
    expect(CowGait.frame(0), 0);
    expect(CowGait.frame(CowGait.stride * 0.3), 1);
    expect(CowGait.frame(CowGait.stride * 1.3), 1);
    expect(CowGait.bob(10, 0), 0); // standing still: no bob
  });

  test('blinks happen now and then, and briefly', () {
    var i = 0;
    final b = Blinker(() => (i++ % 7) / 7);
    var closedFrames = 0;
    for (var f = 0; f < 60 * 20; f++) {
      b.update(1 / 60);
      if (b.closed) closedFrames++;
    }
    expect(closedFrames, greaterThan(0));
    expect(closedFrames, lessThan(60 * 20 * 0.05));
  });
}

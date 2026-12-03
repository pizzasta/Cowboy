import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:yeehaw_patty/game/components/target.dart';
import 'package:yeehaw_patty/game/linda.dart';
import 'package:yeehaw_patty/game/motion.dart';
import 'package:yeehaw_patty/game/tuning.dart';
import 'package:yeehaw_patty/game/ufo.dart';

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

  test('Linda eases to a stop and back up to speed (no snapping)', () {
    final l = LindaEncounter(rng: math.Random(3))..wait = 0;
    l.update(0.016, allowed: true, screenWidth: 400);
    expect(l.visible, isTrue);
    expect(l.speed, 1);
    l.tap(); // she stops to look at you
    final speeds = <double>[];
    for (var i = 0; i < 30; i++) {
      l.update(1 / 60, allowed: true, screenWidth: 400);
      speeds.add(l.speed);
    }
    // Slows gradually: never drops by more than a frame's worth at once.
    for (var i = 1; i < speeds.length; i++) {
      expect(speeds[i - 1] - speeds[i], lessThanOrEqualTo(1 / 60 / 0.4 + 1e-9));
    }
    expect(speeds.last, 0);
    expect(l.look, greaterThan(0.9)); // head turned to the player
    final stopped = l.distance;
    for (var i = 0; i < 120; i++) {
      l.update(1 / 60, allowed: true, screenWidth: 400);
    }
    expect(l.speed, greaterThan(0)); // walking again
    expect(l.distance, greaterThan(stopped));
  });

  test('the UFO glides in, banks, and its beam warms up gradually', () {
    final u = UfoEncounter(
      variant: UfoVariant.abduct,
      fromLeft: true,
      stopX: 200,
      hoverY: 100,
      screenW: 400,
    );
    final xs = <double>[];
    for (var i = 0; i < 96; i++) {
      u.update(1 / 60);
      xs.add(u.x);
    }
    // Eases in and out: slow at both ends, fastest in the middle.
    final early = xs[3] - xs[2], mid = xs[48] - xs[47], late = xs[93] - xs[92];
    expect(mid, greaterThan(early * 3));
    expect(mid, greaterThan(late * 3));
    expect(u.bank.abs(), lessThan(0.19));
    // Beam on: it ramps rather than snapping to full.
    u.update(1 / 60);
    expect(u.phase, UfoPhase.beam);
    expect(u.beam, lessThan(0.3));
    for (var i = 0; i < 60; i++) {
      u.update(1 / 60);
    }
    expect(u.beam, greaterThan(0.9));
  });

  test('the Pickle Taunt is a full stop, so the pause reads', () {
    expect(Tuning.tauntHang, 0);
    expect(Tuning.tauntWindow, greaterThanOrEqualTo(0.8));
  });

  test('the UFO takes Linda all the way up, then flies off', () {
    final u = UfoEncounter(
      variant: UfoVariant.linda,
      fromLeft: true,
      stopX: 200,
      hoverY: 120,
      screenW: 400,
    );
    var maxBeforeSag = 0.0, tuckedFor = 0.0;
    var sagged = false;
    while (u.phase != UfoPhase.leave) {
      u.update(1 / 60);
      if (u.beamOn) {
        if (u.lindaTucked > 0) {
          expect(u.lift, 1, reason: 'once inside, she stays inside');
          tuckedFor = u.lindaTucked;
        }
        if (u.lift < maxBeforeSag - 0.05) sagged = true;
        maxBeforeSag = math.max(maxBeforeSag, u.lift);
      }
    }
    expect(sagged, isTrue, reason: 'she resists for a moment');
    expect(maxBeforeSag, closeTo(1, 0.02), reason: 'completely inside');
    expect(
      tuckedFor,
      greaterThan(0.5),
      reason: 'the saucer holds her inside (and gulps) before it leaves',
    );
    expect(u.takesVictim, isTrue);
    final x0 = u.x;
    while (!u.done) {
      u.update(1 / 60);
    }
    expect(u.x, greaterThan(x0 + 200), reason: 'it flies away');
  });

  test('Linda and the UFO move the same at 30, 60 and 120 FPS', () {
    // Linda stops to chew at random, so compare the average over many
    // walks: the same seed rolls differently at different frame rates.
    double lindaAt(double dt) {
      var total = 0.0;
      for (var seed = 0; seed < 300; seed++) {
        final l = LindaEncounter(rng: math.Random(seed))..wait = 0;
        l.update(dt, allowed: true, screenWidth: 4000);
        final x0 = l.x;
        for (var t = 0.0; t < 3; t += dt) {
          l.update(dt, allowed: true, screenWidth: 4000);
        }
        total += (l.x - x0).abs();
      }
      return total / 300;
    }

    double ufoAt(double dt) {
      final u = UfoEncounter(
        variant: UfoVariant.abduct,
        fromLeft: true,
        stopX: 200,
        hoverY: 100,
        screenW: 400,
      );
      for (var t = 0.0; t < 1.2; t += dt) {
        u.update(dt);
      }
      return u.x;
    }

    for (final dt in [1 / 30, 1 / 120]) {
      expect(lindaAt(dt), closeTo(lindaAt(1 / 60), 4), reason: 'Linda @ $dt');
      expect(ufoAt(dt), closeTo(ufoAt(1 / 60), 6), reason: 'UFO @ $dt');
    }
  });

  test('Linda head turn and grazing ease the same at 30 and 120 FPS', () {
    double run(double fps, LindaMode mode, double Function(LindaEncounter) v) {
      final l = LindaEncounter(rng: math.Random(1))..wait = 0;
      l.update(0.01, allowed: true, screenWidth: 400); // she enters
      l.mode = mode;
      l.modeT = 99;
      final dt = 1 / fps;
      for (var t = 0.0; t < 0.3 - 1e-9; t += dt) {
        l.update(dt, allowed: true, screenWidth: 400);
      }
      return v(l);
    }

    final look30 = run(30, LindaMode.look, (l) => l.look);
    final look120 = run(120, LindaMode.look, (l) => l.look);
    expect((look30 - look120).abs(), lessThan(0.02));
    final g30 = run(30, LindaMode.chew, (l) => l.graze);
    final g120 = run(120, LindaMode.chew, (l) => l.graze);
    expect((g30 - g120).abs(), lessThan(0.02));
    expect(g120, inInclusiveRange(0.5, 0.65)); // eased, not snapped
  });
}

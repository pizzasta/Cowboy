// Light from gunfire and glowing things: gentle, capped, never a flash.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:yeehaw_patty/game/lighting.dart';

void main() {
  const c = Color(0xFFFFCC66);

  test('rapid fire never stacks into a flash', () {
    final l = LightPool();
    for (var i = 0; i < 40; i++) {
      l.add(Offset(i * 3.0, 0), 120, c);
      l.update(0.01);
      expect(l.peak(), lessThanOrEqualTo(LightPool.maxStrength + 1e-9));
      expect(l.count, lessThanOrEqualTo(LightPool.maxPools));
    }
  });

  test('Reduced Flashing: dimmer, and it fades in instead of popping', () {
    final l = LightPool()..add(Offset.zero, 120, c);
    expect(l.peak(reducedFlashing: true), 0);
    l.update(0.03);
    expect(
      l.peak(reducedFlashing: true),
      lessThanOrEqualTo(LightPool.reducedStrength),
    );
    expect(LightPool.reducedStrength, lessThan(LightPool.maxStrength / 2));
  });

  test('each pool fades out and is gone', () {
    final l = LightPool()..add(Offset.zero, 100, c, life: 0.2);
    l.update(0.1);
    expect(l.count, 1);
    l.update(0.11);
    expect(l.count, 0);
    expect(LightPool.envelope(0.3, 0.2), 0);
  });

  /// Count rises of the total light that follow a fall (a "flash" in
  /// the WCAG sense, roughly), sampling at 120 Hz.
  int flashes(void Function(LightPool l, double t) fire, double seconds) {
    final l = LightPool();
    var count = 0, falling = false, last = 0.0;
    for (var t = 0.0; t < seconds; t += 1 / 120) {
      fire(l, t);
      l.update(1 / 120);
      final now = l.peak();
      if (now < last - 0.02) falling = true;
      if (falling && now > last + 0.02) {
        count++;
        falling = false;
      }
      last = now;
    }
    return count;
  }

  test('rapid fire from one gun is one steady glow, not a strobe', () {
    // 8 shots a second for 3 seconds (faster than any weapon fires).
    var next = 0.0;
    final rises = flashes((l, t) {
      if (t >= next) {
        l.add(const Offset(50, 400), 60, c, key: 'muzzle');
        next += 1 / 8;
      }
    }, 3);
    expect(rises, 0);
  });

  test('slow fire still flashes each shot, at most 3 a second', () {
    for (final rate in [1.0, 2.0, 3.0, 5.0, 10.0]) {
      var next = 0.0;
      final rises = flashes((l, t) {
        if (t >= next) {
          l.add(const Offset(50, 400), 60, c, key: 'muzzle');
          next += 1 / rate;
        }
      }, 3);
      expect(rises, lessThanOrEqualTo(9), reason: '$rate shots/s');
    }
    var next = 0.0;
    expect(
      flashes((l, t) {
        if (t >= next) {
          l.add(const Offset(50, 400), 60, c, key: 'muzzle');
          next += 1;
        }
      }, 3),
      2,
    );
  });

  test('a held pool rises, stays, then fades out and is gone', () {
    expect(LightPool.level(0.1, 0.2, 0.3), 1);
    expect(LightPool.level(0.4, 0.2, 0.3), closeTo(0.25, 1e-9));
    expect(LightPool.level(0.5, 0.2, 0.3), 0);
    final l = LightPool();
    for (var i = 0; i < 10; i++) {
      l.add(Offset.zero, 60, c, key: 'k');
      l.update(0.1);
    }
    expect(l.count, 1);
    l.update(1);
    expect(l.count, 0);
  });

  test('renders', () {
    final rec = PictureRecorder();
    final canvas = Canvas(rec);
    final l = LightPool()..add(const Offset(50, 50), 80, c);
    l.render(canvas);
    l.render(canvas, reducedFlashing: true);
    LightPool.glow(canvas, Offset.zero, 40, c, 0.2, squash: 0.3);
    rec.endRecording().dispose();
  });
}

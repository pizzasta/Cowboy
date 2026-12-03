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

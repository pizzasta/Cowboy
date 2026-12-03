// The tiny-alien parade after the UFO takes Linda: three fall out one after
// another, get up, walk off in single file, and the last one trips.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:yeehaw_patty/game/tiny_aliens.dart';

void main() {
  AlienParade parade({double hatchX = 120}) => AlienParade(
    hatchX: hatchX,
    hatchY: 140,
    groundY: 420,
    screenW: 390,
    height: 28,
    rng: math.Random(3),
  );

  test('three fall out one after another and land', () {
    final p = parade();
    final fellAt = <int, double>{};
    for (var t = 0.0; t < 4; t += 1 / 60) {
      p.update(1 / 60);
      for (final a in p.aliens) {
        if (a.pose != AlienPose.waiting) fellAt.putIfAbsent(a.index, () => t);
      }
    }
    expect(fellAt.length, AlienParade.count);
    expect(fellAt[1]! - fellAt[0]!, closeTo(AlienParade.dropGap, 0.05));
    expect(fellAt[2]! - fellAt[1]!, closeTo(AlienParade.dropGap, 0.05));
    expect(p.allLanded, isTrue);
    for (final a in p.aliens) {
      expect(a.y, 420, reason: 'everyone ends up on the ground');
    }
  });

  test('single file away from the saucer; only the last one trips', () {
    final p = parade();
    expect(p.dir, 1, reason: 'saucer on the left: they head right');
    final tripped = <int>{};
    final sprites = <String>{};
    var ran = false;
    var inOrder = true;
    for (var t = 0.0; t < 30 && !p.done; t += 1 / 60) {
      p.update(1 / 60);
      for (final a in p.aliens) {
        if (a.visible) sprites.add(a.sprite);
        if (a.pose == AlienPose.tripped) tripped.add(a.index);
        if (a.pose == AlienPose.running) ran = true;
      }
      final walkers = [
        for (final a in p.aliens)
          if (a.pose == AlienPose.walking) a,
      ];
      for (var i = 1; i < walkers.length; i++) {
        if (walkers[i].x > walkers[i - 1].x + 0.5) inOrder = false;
      }
    }
    expect(tripped, {AlienParade.count - 1});
    expect(
      sprites,
      containsAll(<String>{
        'alien_tumble',
        'alien_getup',
        'alien_think',
        'alien_walk',
        'alien_trip',
      }),
      reason: 'every pose gets its drawing',
    );
    expect(ran, isTrue, reason: 'he runs to catch up');
    expect(inOrder, isTrue, reason: 'the leader stays in front');
    expect(p.done, isTrue, reason: 'they all leave the screen');
  });

  test('from a saucer on the right, they walk left', () {
    final p = parade(hatchX: 300);
    expect(p.dir, -1);
    for (var t = 0.0; t < 30 && !p.done; t += 1 / 60) {
      p.update(1 / 60);
    }
    expect(p.done, isTrue);
  });
}

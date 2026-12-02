import 'package:flutter_test/flutter_test.dart';
import 'package:yeehaw_patty/game/components/target.dart';
import 'package:yeehaw_patty/game/motion.dart';

void main() {
  Target target(TargetKind kind) => Target(
    kind: kind,
    motion: Motion.road,
    asset: 'test',
    baseWidth: 80,
    baseHeight: 80,
  )..x = 100;

  tearDown(() => MotionPrefs.reduced = false);

  test('recoil moves away from impact and settles', () {
    final t = target(TargetKind.classic);
    t.hitReact(50);
    t.updateAnimation(1 / 60);
    expect(t.knock.value, greaterThan(0));
    for (var i = 0; i < 240; i++) {
      t.updateAnimation(1 / 60);
    }
    expect(t.knock.value.abs(), lessThan(0.01));
    expect(t.wobble.value.abs(), lessThan(0.01));
  });

  test('heavy enemies recoil less than ordinary burgers', () {
    final light = target(TargetKind.classic);
    final heavy = target(TargetKind.boss);
    light.hitReact(50);
    heavy.hitReact(50);
    expect(heavy.knock.velocity.abs(), lessThan(light.knock.velocity.abs()));
  });

  test('reduced motion decreases impact amplitude', () {
    final normal = target(TargetKind.classic);
    normal.hitReact(50);
    MotionPrefs.reduced = true;
    final reduced = target(TargetKind.classic);
    reduced.hitReact(50);
    expect(reduced.knock.velocity.abs(), lessThan(normal.knock.velocity.abs()));
    expect(
      reduced.wobble.velocity.abs(),
      lessThan(normal.wobble.velocity.abs()),
    );
  });

  test('every death animation completes and can be removed', () {
    for (final style in DeathStyle.values) {
      final t = target(TargetKind.classic);
      expect(t.finished, isFalse);
      t.kill(style);
      expect(t.dead, isTrue);
      expect(t.finished, isFalse);
      for (var i = 0; i < 120; i++) {
        t.updateDeath(1 / 60);
      }
      expect(t.finished, isTrue, reason: style.name);
    }
  });

  test('cosmetic recoil does not move the logical hit center', () {
    final t = target(TargetKind.classic);
    final radius = t.radius;
    t.hitReact(50);
    t.updateAnimation(1 / 30);
    expect(t.x, 100);
    expect(t.radius, radius);
  });
}

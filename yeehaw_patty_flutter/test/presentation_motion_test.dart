import 'package:flutter_test/flutter_test.dart';
import 'package:yeehaw_patty/game/motion.dart';
import 'package:yeehaw_patty/game/components/target.dart';

void main() {
  tearDown(() => MotionPrefs.reduced = false);
  test('landing pulse joins continuously at cycle boundary', () {
    expect(landingPulse(0, 0.2), closeTo(landingPulse(0.999999, 0.2), 0.0001));
    expect(landingPulse(0.5, 0.2), 0);
  });
  test('road poses remain finite and subtle', () {
    for (final kind in TargetKind.values) {
      for (var i = 0; i < 300; i++) {
        final pose = roadGait(kind, i / 60, 0.3, 1, 1);
        expect(pose.lift.isFinite, isTrue);
        expect(pose.stretch, inInclusiveRange(0.93, 1.07));
        expect(pose.tilt.isFinite, isTrue);
      }
    }
  });
  test('reduced motion scales landing and lift', () {
    final normal = roadGait(TargetKind.doubleBacon, 0.2, 0, 1, 1);
    MotionPrefs.reduced = true;
    final reduced = roadGait(TargetKind.doubleBacon, 0.2, 0, 1, 1);
    expect(reduced.lift, closeTo(normal.lift * 0.25, 0.00001));
    expect(reduced.stretch - 1, closeTo((normal.stretch - 1) * 0.25, 0.00001));
  });
}

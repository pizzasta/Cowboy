/// Shared animation helpers: damped springs, easing, and per-enemy
/// "movement personalities".
///
/// All motion here is delta-time based, so it looks the same at 30, 60 or
/// 120 FPS. Everything is pure math (no canvas), so it can be unit-tested.
///
/// House rules for the illustrated art:
/// - Squash and stretch stay under ~6% and keep the area roughly constant,
///   so the detailed drawings never look rubbery.
/// - Rotations stay small (a few degrees) unless something is flying.
/// - With Reduced Motion on, callers scale amplitudes by [MotionPrefs.scale].
library;

import 'dart:math' as math;

import 'components/target.dart' show TargetKind;

/// Global motion preferences (set from the Settings screen).
class MotionPrefs {
  /// Reduced Motion: idle loops, bobbing and wobbles are toned way down.
  static bool reduced = false;

  /// Multiplier for decorative motion amplitudes.
  static double get scale => reduced ? 0.25 : 1.0;
}

/// A damped spring (semi-implicit Euler, sub-stepped so it stays stable on
/// slow frames). Use it for recoil, rocking, landings and head turns: you
/// kick it with [impulse] or move its [target], and it settles naturally.
class Spring {
  Spring({this.stiffness = 180, this.damping = 14, this.value = 0})
    : target = value;

  /// Higher = snappier.
  double stiffness;

  /// Higher = settles with less wobble. ~2*sqrt(stiffness) is critical.
  double damping;
  double value;
  double velocity = 0;
  double target;

  void impulse(double v) => velocity += v;

  void update(double dt) {
    // Sub-step at <= 1/120 s so big dt (a hitch) can't blow it up.
    var left = math.min(dt, 0.1);
    while (left > 0) {
      final h = math.min(left, 1 / 120);
      final force = -stiffness * (value - target) - damping * velocity;
      velocity += force * h;
      value += velocity * h;
      left -= h;
    }
  }

  /// True once it has (visibly) come to rest.
  bool get settled => (value - target).abs() < 0.001 && velocity.abs() < 0.001;

  void reset([double v = 0]) {
    value = v;
    target = v;
    velocity = 0;
  }
}

/// Frame-rate independent exponential approach: moves [current] toward
/// [target], covering ~63% of the gap every [timeConstant] seconds.
double approach(double current, double target, double dt, double timeConstant) {
  if (timeConstant <= 0) return target;
  return target + (current - target) * math.exp(-dt / timeConstant);
}

/// Frame-rate independent per-frame decay: `x *= base` at 60 FPS.
double decay60(double base, double dt) => math.pow(base, dt * 60).toDouble();

double easeInOutCubic(double t) {
  t = t.clamp(0.0, 1.0);
  return t < 0.5 ? 4 * t * t * t : 1 - math.pow(-2 * t + 2, 3) / 2;
}

double easeOutCubic(double t) =>
    1 - math.pow(1 - t.clamp(0.0, 1.0), 3).toDouble();

double easeInQuad(double t) {
  t = t.clamp(0.0, 1.0);
  return t * t;
}

/// Velocity of [easeInOutCubic] (d/dt), for banking into a turn.
double easeInOutCubicSlope(double t) {
  t = t.clamp(0.0, 1.0);
  return t < 0.5 ? 12 * t * t : 3 * math.pow(-2 * t + 2, 2).toDouble();
}

/// Continuous landing compression centered on the stride boundary.
/// Both ends of the cycle meet at the same pose, avoiding a one-frame snap.
double landingPulse(double cycle, double width) {
  final phase = cycle % 1.0;
  // Brief compression on contact, followed by a longer recovery.
  final distance = phase < 0.5 ? phase : (1 - phase) * 2;
  final t = (1 - distance / width).clamp(0.0, 1.0).toDouble();
  return t * t * (3 - 2 * t);
}

/// One frame of an enemy's gait: added on top of its path.
class GaitPose {
  const GaitPose({this.lift = 0, this.stretch = 1, this.tilt = 0});

  /// Pixels above the path (already scaled by distance).
  final double lift;

  /// Vertical scale; horizontal is 1/sqrt(stretch) so volume is kept.
  final double stretch;

  /// Extra rotation (radians).
  final double tilt;
}

/// Per-enemy movement personality on the road.
///
/// [age] is the target's age, [phase] and [rate] are its personal random
/// offsets (so a crowd never bounces in sync), [p] is road progress 0..1
/// (things in the distance move less).
GaitPose roadGait(
  TargetKind kind,
  double age,
  double phase,
  double rate,
  double p,
) {
  final m = MotionPrefs.scale;
  final near = 0.35 + 0.65 * p;
  switch (kind) {
    case TargetKind.doubleBacon:
      // Heavy: slow wind-up, a big hang, and a hard landing.
      final cycle = (age * 1.15 * rate + phase) % 1.0;
      // Hop shape: quick off the ground, slow over the top, drops hard.
      final hop = math.sin(math.pi * math.pow(cycle, 0.8));
      final landing = landingPulse(cycle, 0.20);
      // A small delayed rebound after compression, without moving the path.
      final rebound = math.sin(
        math.pi * ((cycle - 0.12) / 0.24).clamp(0.0, 1.0),
      );
      return GaitPose(
        lift: hop * 14 * near * m,
        stretch: 1 - 0.06 * landing * m + (0.02 * hop + 0.012 * rebound) * m,
        tilt: math.sin(cycle * math.pi * 2) * 0.03 * m,
      );
    case TargetKind.boss:
      // Deliberate, earth-shaking steps.
      final cycle = (age * 0.8 * rate + phase) % 1.0;
      final step = math.sin(math.pi * cycle);
      final landing = landingPulse(cycle, 0.17);
      return GaitPose(
        lift: step * 8 * near * m,
        stretch: 1 - 0.05 * landing * m + 0.008 * step * m,
        tilt: math.sin(cycle * math.pi * 2) * 0.025 * m,
      );
    case TargetKind.ninetyNine:
    case TargetKind.miniSlider:
      // Quick, twitchy little hops with random-feeling timing.
      final t = age * 3.4 * rate + phase;
      final cycle = t % 1.0;
      final skip = _hash(t.floor() + (phase * 97).floor()) < 0.3;
      final hop = skip ? 0.0 : math.sin(math.pi * cycle);
      return GaitPose(
        lift: hop * 7 * near * m,
        stretch:
            1 +
            0.04 * hop * m -
            (skip
                ? 0.0
                : 0.025 *
                      math.sin(math.pi * cycle) *
                      landingPulse(cycle, 0.28) *
                      m),
        tilt:
            (_hash(t.floor() * 3 + 1) - 0.5) *
            0.2 *
            math.sin(math.pi * cycle) *
            m,
      );
    default:
      // Classic: energetic but uneven, never a metronome.
      final t = age * 2.3 * rate + phase;
      final cycle = t % 1.0;
      final height = 0.65 + 0.35 * _hash(t.floor() + (phase * 53).floor());
      final hop = math.sin(math.pi * cycle) * height;
      final landing = landingPulse(cycle, 0.11);
      return GaitPose(
        lift: hop * 9 * near * m,
        stretch: 1 + 0.035 * hop * m - 0.04 * landing * m,
        tilt: math.sin(t * math.pi) * 0.05 * m,
      );
  }
}

/// A little flutter for things in the air (lobbed burgers, mini sliders).
GaitPose airGait(TargetKind kind, double age, double phase, double rate) {
  final m = MotionPrefs.scale;
  if (kind == TargetKind.miniSlider) {
    return GaitPose(
      stretch: 1 + math.sin(age * 19 * rate + phase * 6) * 0.03 * m,
      tilt: math.sin(age * 13 * rate + phase * 6) * 0.08 * m,
    );
  }
  return GaitPose(
    stretch: 1 + math.sin(age * 9 * rate + phase * 6) * 0.025 * m,
  );
}

/// Deterministic 0..1 noise for an integer (stable per cycle).
double _hash(int n) {
  var x = (n * 374761393 + 668265263) & 0x7fffffff;
  x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff;
  return (x & 0xffff) / 0xffff;
}

/// Linda's four-legged walk, driven by distance travelled (not time), so her
/// legs never skate when she speeds up or slows down.
class CowGait {
  /// Pixels per full stride (all four legs).
  static const stride = 46.0;

  /// Walk-cycle position 0..1 from total distance walked.
  static double cycle(double distance) => (distance / stride) % 1.0;

  /// Which of 4 walk frames to show (for `encounter_linda_walk_1..4`).
  static int frame(double distance) => (cycle(distance) * 4).floor() % 4;

  /// Body bob (px): two small dips per stride (each pair of legs lands).
  static double bob(double distance, double speed01) =>
      (math.sin(cycle(distance) * math.pi * 4)).abs() * 2.4 * speed01;

  /// Gentle side-to-side roll of a heavy walker.
  static double roll(double distance, double speed01) =>
      math.sin(cycle(distance) * math.pi * 2) * 0.03 * speed01;

  /// Head nod in time with the front legs (radians, for a head layer).
  static double headNod(double distance, double speed01) =>
      math.sin(cycle(distance) * math.pi * 4 + 0.6) * 0.05 * speed01;
}

/// Blinks at natural, slightly irregular intervals (2.5–6 s, with the odd
/// double blink). Call [update] every frame; [closed] is true for ~120 ms.
class Blinker {
  Blinker(this._rand) : _next = 1 + _rand() * 3;

  final double Function() _rand;
  double _next;
  double _t = 0;
  bool _double = false;

  /// 0 = open, 1 = fully closed.
  double amount = 0;
  bool get closed => amount > 0.5;

  void update(double dt) {
    _next -= dt;
    if (_next <= 0 && _t <= 0) {
      _t = 0.13;
      if (_double) {
        _double = false;
        _next = 2.5 + _rand() * 3.5;
      } else if (_rand() < 0.15) {
        _double = true;
        _next = 0.22;
      } else {
        _next = 2.5 + _rand() * 3.5;
      }
    }
    if (_t > 0) {
      _t = math.max(0, _t - dt);
      final k = 1 - _t / 0.13;
      amount = math.sin(k * math.pi);
    } else {
      amount = 0;
    }
  }
}

/// How Alvie feels, for his tail and ears.
enum CatMood { calm, asleep, annoyed, nervous, happy }

/// Alvie's tail and ears, moving on their own (not with the chair).
///
/// The tail sways in two unrelated rhythms so it never ticks like a
/// metronome; its speed and size follow his mood: a lazy drift when calm,
/// barely anything asleep, a sharp lash when annoyed, a quick flick when
/// nervous. Each ear twitches by itself now and then (springs, so a twitch
/// overshoots a hair and settles), and both flick at a loud noise.
///
/// Angles are radians for `canvas.rotate` (clockwise is positive), already
/// scaled by Reduced Motion. Each ear's angle is positive when it flicks
/// outward from the head.
class CatTailEars {
  CatTailEars(this._rand)
    : _nextLeft = 1 + _rand() * 3,
      _nextRight = 2 + _rand() * 4;

  final double Function() _rand;

  /// Largest tail swing (radians), before Reduced Motion.
  static const maxTail = 0.09;

  /// Largest ear flick (radians), before Reduced Motion.
  static const maxEar = 0.3;

  final Spring _left = Spring(stiffness: 420, damping: 18);
  final Spring _right = Spring(stiffness: 420, damping: 18);
  double _nextLeft, _nextRight;
  double _lash = 0; // tail phase, advanced at the mood's speed
  CatMood mood = CatMood.calm;

  double get tail {
    final (amp, _) = _tailStyle;
    final s = math.sin(_lash) * 0.75 + math.sin(_lash * 0.43 + 1.1) * 0.25;
    return (s * amp).clamp(-maxTail, maxTail) * MotionPrefs.scale;
  }

  double get leftEar => _left.value.clamp(-maxEar, maxEar) * MotionPrefs.scale;
  double get rightEar =>
      _right.value.clamp(-maxEar, maxEar) * MotionPrefs.scale;

  (double, double) get _tailStyle => switch (mood) {
    CatMood.asleep => (0.025, 0.7),
    CatMood.calm => (0.055, 1.6),
    CatMood.happy => (0.07, 2.8),
    CatMood.annoyed => (0.09, 5.2),
    CatMood.nervous => (0.06, 8.0),
  };

  /// A loud noise: both ears flick (and he'll twitch again soon after).
  void startle([double strength = 1]) {
    final k = strength.clamp(0.0, 1.0);
    _left.impulse(-9 * k);
    _right.impulse(-9 * k);
  }

  void update(double dt) {
    _lash += dt * _tailStyle.$2;
    final sleepy = mood == CatMood.asleep;
    _nextLeft -= dt;
    _nextRight -= dt;
    // One ear at a time, at irregular gaps; rarer asleep, more often edgy.
    final often = mood == CatMood.nervous || mood == CatMood.annoyed;
    double gap() => sleepy
        ? 6 + _rand() * 8
        : often
        ? 1.2 + _rand() * 2.5
        : 2.5 + _rand() * 5;
    if (_nextLeft <= 0) {
      _left.impulse(10 + _rand() * 5);
      _nextLeft = gap();
    }
    if (_nextRight <= 0) {
      _right.impulse(10 + _rand() * 5);
      _nextRight = gap();
    }
    // Nervous ears sit a little back the whole time.
    final back = mood == CatMood.nervous ? -0.12 : 0.0;
    _left.target = back;
    _right.target = back;
    _left.update(dt);
    _right.update(dt);
  }
}

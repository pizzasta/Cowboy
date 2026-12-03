import 'dart:math' as math;

/// How a UFO abduction plays out.
enum UfoVariant {
  /// Beam up one panicking burger. The classic.
  abduct,

  /// The burger refuses: it clings on, the beam gives up, it runs off.
  refuses,

  /// The burger slips out of the beam halfway, then gets reeled back in.
  escapes,

  /// Extremely rare: they try to take Linda. She is not impressed.
  linda,
}

enum UfoPhase { enter, beam, leave, done }

/// The UFO abduction: a rare, harmless, comedic encounter. It never hurts
/// Patty, Alvie or Linda, and it isn't an enemy (it can't be shot).
///
/// Pure logic (timing, positions, phases) so it can be tested; YeehawGame
/// draws it and moves the victim.
class UfoEncounter {
  UfoEncounter({
    required this.variant,
    required this.fromLeft,
    required this.stopX,
    required this.hoverY,
    required this.screenW,
    this.upsideDown = false,
  }) : x = fromLeft ? -120 : screenW + 120;

  final UfoVariant variant;
  final bool fromLeft;
  final double stopX, hoverY, screenW;

  /// During Fever Dream the saucer flies upside down.
  final bool upsideDown;

  static const enterTime = 1.6;
  static const beamTime = 2.6;
  static const leaveTime = 1.4;

  UfoPhase phase = UfoPhase.enter;
  double t = 0; // time in the current phase
  double x;
  double age = 0;

  /// 0 = victim on the ground, 1 = inside the saucer.
  double lift = 0;

  /// Horizontal speed (px/s), for banking into turns.
  double vx = 0;

  /// Bank angle (radians): leans into its motion, eased.
  double bank = 0;

  /// Beam strength 0..1: it warms up instead of snapping on, and fades out.
  double beam = 0;

  bool get beamOn => phase == UfoPhase.beam;
  bool get done => phase == UfoPhase.done;
  double get y => hoverY + math.sin(age * 2.4) * 6 - _leaveRise;
  double get _leaveRise =>
      phase == UfoPhase.leave ? (t / leaveTime) * (t / leaveTime) * 260 : 0;

  /// Did the victim end up inside? (false for refuses / linda)
  bool get takesVictim =>
      variant == UfoVariant.abduct || variant == UfoVariant.escapes;

  /// Advances the encounter. Returns the phase it just entered, if any.
  UfoPhase? update(double dt) {
    age += dt;
    t += dt;
    final oldX = x;
    final r = _update(dt);
    if (dt > 0) vx = (x - oldX) / dt;
    // Lean into the motion (max ~10°), settling smoothly.
    final want = (vx / 600).clamp(-0.18, 0.18);
    bank += (want - bank) * math.min(1, dt * 6);
    // Beam: warms up over ~0.5 s, powers down over ~0.3 s.
    final beamWant = beamOn ? 1.0 : 0.0;
    beam += (beamWant - beam) * math.min(1, dt * (beamOn ? 4 : 8));
    return r;
  }

  UfoPhase? _update(double dt) {
    switch (phase) {
      case UfoPhase.enter:
        // Accelerates in, then decelerates to a hover (ease in and out).
        final k = math.min(1.0, t / enterTime);
        final ease = k < 0.5
            ? 4 * k * k * k
            : 1 - math.pow(-2 * k + 2, 3).toDouble() / 2;
        final from = fromLeft ? -120.0 : screenW + 120;
        x = from + (stopX - from) * ease;
        if (t >= enterTime) return _go(UfoPhase.beam);
      case UfoPhase.beam:
        final duration = variant == UfoVariant.linda && const bool.fromEnvironment('YP_LINDA_PLAYTEST') ? 6.0 : beamTime;
        final k = (t / duration).clamp(0.0, 1.0);
        lift = switch (variant) {
          UfoVariant.abduct => k * k,
          // Halfway up, slips out and drops, then gets yanked in for good.
          UfoVariant.escapes =>
            k < 0.45
                ? (k / 0.45) * 0.55
                : (k < 0.6
                      ? 0.55 - (k - 0.45) / 0.15 * 0.4
                      : 0.15 + (k - 0.6) / 0.4 * 0.85),
          // Rises a little, holds on for dear life, the beam gives up.
          UfoVariant.refuses =>
            k < 0.7
                ? math.sin(k / 0.7 * math.pi / 2) * 0.28
                : 0.28 * (1 - (k - 0.7) / 0.3),
          // Linda floats a few inches, then gets put back. Rejected.
          UfoVariant.linda =>
            const bool.fromEnvironment('YP_LINDA_PLAYTEST')
                ? k * k
                : (k < 0.6 ? (k / 0.6) * 0.12 : 0.12 * (1 - (k - 0.6) / 0.4)),
        };
        if (t >= duration) return _go(UfoPhase.leave);
      case UfoPhase.leave:
        x += (fromLeft ? 1 : -1) * dt * (180 + t * 260);
        if (t >= leaveTime) return _go(UfoPhase.done);
      case UfoPhase.done:
        break;
    }
    return null;
  }

  UfoPhase _go(UfoPhase p) {
    phase = p;
    t = 0;
    return p;
  }

  /// Picks a variant: mostly the classic abduction; Linda only if she's
  /// actually on screen, and even then rarely.
  static UfoVariant pick(math.Random rng, {required bool lindaVisible}) {
    if (lindaVisible && rng.nextDouble() < 0.5) return UfoVariant.linda;
    final r = rng.nextDouble();
    if (r < 0.12) return UfoVariant.refuses;
    if (r < 0.24) return UfoVariant.escapes;
    return UfoVariant.abduct;
  }
}

import 'dart:math' as math;
import 'dart:ui';

/// How a UFO abduction plays out.
enum UfoVariant {
  /// Beam up one panicking burger. The classic.
  abduct,

  /// The burger refuses: it clings on, the beam gives up, it runs off.
  refuses,

  /// The burger slips out of the beam halfway, then gets reeled back in.
  escapes,

  /// Extremely rare: they take Linda. She is not impressed, and she
  /// comes back later with opinions.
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

  /// Linda is heavier, and objects: her beam takes longer.
  static const lindaBeamTime = 5.6;
  double get _beamTime =>
      variant == UfoVariant.linda ? lindaBeamTime : beamTime;
  static const leaveTime = 1.4;

  /// Fraction of Linda's beam at which she is all the way inside. The rest
  /// is the saucer shaking (something went wrong in there) and three tiny
  /// aliens falling out.
  static const lindaTuckedFrom = 0.66;

  /// After Linda is in: seconds of shaking, then the aliens drop.
  static const lindaTroubleTime = 0.9;

  /// Seconds until Linda is all the way in (only while her beam is on).
  double get lindaUntilTucked => variant == UfoVariant.linda && beamOn
      ? _beamTime * lindaTuckedFrom - t
      : double.infinity;

  /// Seconds since Linda went all the way in (0 until then).
  double get lindaTucked => variant == UfoVariant.linda && beamOn
      ? math.max(0.0, t - _beamTime * lindaTuckedFrom)
      : 0;

  static double _lindaLift(double k) {
    if (k >= 1) return 1;
    if (k < 0.3) return math.sin(k / 0.3 * math.pi / 2) * 0.18;
    if (k < 0.45) return 0.18 - (k - 0.3) / 0.15 * 0.1;
    return 0.08 + math.pow((k - 0.45) / 0.55, 1.6).toDouble() * 0.92;
  }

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

  /// Did the victim end up inside? (false for refuses)
  bool get takesVictim => variant != UfoVariant.refuses;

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
        final k = (t / _beamTime).clamp(0.0, 1.0);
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
          // Linda: a reluctant wobble off the grass, a sag back down as
          // the beam strains, then all the way up and into the hatch, and
          // the last [lindaTuckedFrom] of the beam she's tucked inside.
          UfoVariant.linda => _lindaLift(k / lindaTuckedFrom),
        };
        if (t >= _beamTime) return _go(UfoPhase.leave);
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

/// A plain code-drawn saucer, centred on the origin and [w] x [h], for when
/// the encounter_ufo artwork is missing or fails to load.
void drawFallbackSaucer(Canvas canvas, double w, double h) {
  // Glass dome.
  canvas.drawOval(
    Rect.fromCenter(
      center: Offset(0, -h * 0.12),
      width: w * 0.42,
      height: h * 0.62,
    ),
    Paint()..color = const Color(0xFFA9E8F2),
  );
  canvas.drawOval(
    Rect.fromCenter(
      center: Offset(-w * 0.06, -h * 0.24),
      width: w * 0.1,
      height: h * 0.14,
    ),
    Paint()..color = const Color(0xCCFFFFFF),
  );
  // Hull, with a darker underside and an outline.
  final hull = Rect.fromCenter(
    center: Offset(0, h * 0.1),
    width: w,
    height: h * 0.46,
  );
  canvas.drawOval(hull, Paint()..color = const Color(0xFF8E97A3));
  canvas.drawOval(
    Rect.fromCenter(
      center: Offset(0, h * 0.18),
      width: w * 0.82,
      height: h * 0.26,
    ),
    Paint()..color = const Color(0xFF5D6570),
  );
  canvas.drawOval(
    hull,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, w * 0.012)
      ..color = const Color(0xFF2B2F36),
  );
  // Hatch, where the beam comes out.
  canvas.drawOval(
    Rect.fromCenter(
      center: Offset(0, h * 0.3),
      width: w * 0.2,
      height: h * 0.1,
    ),
    Paint()..color = const Color(0xFF3B8F3B),
  );
}

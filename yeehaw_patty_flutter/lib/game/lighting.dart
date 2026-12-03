// Light that falls on the scenery.
//
// Gunfire warms the ground for a moment at the muzzle and where the shot
// lands; the UFO's beam pools on the ground; glowing burgers tint the road.
// Light is drawn on the painting only, under everything you shoot, so it
// never lowers a target's contrast. It is gentle by design: every pool is
// capped in strength, overlapping shots don't stack into a flash, and with
// Reduced Flashing a pool fades in and out slowly instead of popping.
//
// Photosensitivity: light from the same source (say, the muzzle) that comes
// back sooner than [minFlashGap] keeps the existing pool lit instead of
// flashing again, so rapid fire reads as one steady glow, never a strobe.
// A single shot still gets its quick flash. (WCAG: no more than three
// flashes in any one second; see docs/PHOTOSENSITIVITY.md.)

import 'dart:math' as math;
import 'dart:ui';

class _Pool {
  _Pool(this.at, this.radius, this.color, this.life, this.strength, this.key);
  Offset at;
  final double radius, life;
  double strength;
  final Color color;
  final String? key;
  double t = 0;

  /// Held steady until this age (rapid repeats of one source) ...
  double hold = 0;

  /// ... at this brightness: wherever it had got to when the repeats began,
  /// so turning a fading flash into a steady glow never brightens it again.
  double held = 1;
}

class LightPool {
  /// Never more pools than this (the oldest goes first).
  static const maxPools = 10;

  /// The brightest a pool, or all of them together, may get.
  static const maxStrength = 0.32;

  /// With Reduced Flashing: dimmer, and no sudden onset.
  static const reducedStrength = 0.14;
  static const reducedAttack = 0.12;

  /// Light from one source repeating faster than this (3 a second) is held
  /// steady instead of flashing each time.
  static const minFlashGap = 1 / 3;

  final List<_Pool> _pools = [];

  /// Per source: when it last lit, and the pool it lit.
  final Map<String, (double, _Pool)> _last = {};
  double _now = 0;

  int get count => _pools.length;

  /// A short flash of light at [at] (gunfire, an impact). Light with the
  /// same [key] counts as one source: if it comes back within
  /// [minFlashGap], near where it was, it doesn't flash again. The pool
  /// already there stays lit and follows it, or, if that one has just gone
  /// out, the new one is held lit while the source keeps going. So a burst
  /// of rapid fire is at most one flash in and one fade out.
  void add(
    Offset at,
    double radius,
    Color color, {
    double life = 0.16,
    double strength = 1,
    String? key,
  }) {
    final s = strength.clamp(0.0, 1.0);
    final prev = key == null ? null : _last[key];
    final repeat =
        prev != null &&
        _now - prev.$1 < minFlashGap &&
        (prev.$2.at - at).distance <= radius * 0.6;
    if (repeat && _pools.contains(prev.$2)) {
      final p = prev.$2..at = at;
      if (p.hold <= 0) p.held = level(p.t, p.life, 0);
      p.hold = math.max(p.hold, p.t + minFlashGap);
      _last[key!] = (_now, p);
      return;
    }
    if (_pools.length >= maxPools) _pools.removeAt(0);
    final pool = _Pool(at, radius, color, life, s, key);
    if (repeat) pool.hold = minFlashGap;
    _pools.add(pool);
    if (key != null) _last[key] = (_now, pool);
  }

  void clear() {
    _pools.clear();
    _last.clear();
  }

  void update(double dt) {
    _now += dt;
    for (final p in _pools) {
      p.t += dt;
    }
    _pools.removeWhere((p) => p.t >= p.hold + p.life);
  }

  /// A pool's brightness now, 0..1 of its own strength: a one-off flash
  /// follows [envelope]; a held pool rises, stays, then fades out.
  static double level(
    double t,
    double life,
    double hold, {
    double held = 1,
    bool reduced = false,
  }) {
    if (hold <= 0) return envelope(t, life, reduced: reduced);
    final attack = reduced ? math.min(reducedAttack, life * 0.5) : 0.0;
    final rise = attack > 0 ? (t / attack).clamp(0.0, 1.0) : 1.0;
    if (t < hold) return math.min(rise, held);
    final fall = (1 - (t - hold) / life).clamp(0.0, 1.0);
    return held * fall * fall;
  }

  double _level(_Pool p, bool reduced) =>
      level(p.t, p.life, p.hold, held: p.held, reduced: reduced);

  /// How bright pool [i] is now, 0..1 of its own strength.
  static double envelope(double t, double life, {bool reduced = false}) {
    if (life <= 0 || t >= life) return 0;
    final attack = reduced ? math.min(reducedAttack, life * 0.5) : 0.0;
    final rise = attack > 0 ? (t / attack).clamp(0.0, 1.0) : 1.0;
    final fall = 1 - t / life;
    return rise * fall * fall;
  }

  /// Total light at its peak right now, for the cap (tests use it too).
  double peak({bool reducedFlashing = false}) {
    final cap = reducedFlashing ? reducedStrength : maxStrength;
    var sum = 0.0;
    for (final p in _pools) {
      sum += p.strength * _level(p, reducedFlashing);
    }
    return math.min(cap, sum * cap);
  }

  void render(Canvas canvas, {bool reducedFlashing = false}) {
    if (_pools.isEmpty) return;
    final cap = reducedFlashing ? reducedStrength : maxStrength;
    // Overlapping pools share the cap instead of stacking up.
    var sum = 0.0;
    for (final p in _pools) {
      sum += p.strength * _level(p, reducedFlashing);
    }
    final share = sum > 1 ? 1 / sum : 1.0;
    for (final p in _pools) {
      final a = cap * share * p.strength * _level(p, reducedFlashing);
      if (a < 0.004) continue;
      glow(canvas, p.at, p.radius, p.color, a);
    }
  }

  /// A soft round pool of light, added onto what's beneath.
  static void glow(
    Canvas canvas,
    Offset at,
    double radius,
    Color color,
    double alpha, {
    double squash = 1,
  }) {
    if (radius <= 0 || alpha <= 0) return;
    final a = alpha.clamp(0.0, 1.0);
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(1, squash);
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = Gradient.radial(
          Offset.zero,
          radius,
          [
            color.withValues(alpha: a),
            color.withValues(alpha: a * 0.35),
            color.withValues(alpha: 0),
          ],
          const [0, 0.45, 1],
        ),
    );
    canvas.restore();
  }
}

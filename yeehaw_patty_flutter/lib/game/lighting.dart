// Light that falls on the scenery.
//
// Gunfire warms the ground for a moment at the muzzle and where the shot
// lands; the UFO's beam pools on the ground; glowing burgers tint the road.
// Light is drawn on the painting only, under everything you shoot, so it
// never lowers a target's contrast. It is gentle by design: every pool is
// capped in strength, overlapping shots don't stack into a flash, and with
// Reduced Flashing a pool fades in and out slowly instead of popping.

import 'dart:math' as math;
import 'dart:ui';

class _Pool {
  _Pool(this.at, this.radius, this.color, this.life, this.strength);
  final Offset at;
  final double radius, life, strength;
  final Color color;
  double t = 0;
}

class LightPool {
  /// Never more pools than this (the oldest goes first).
  static const maxPools = 10;

  /// The brightest a pool, or all of them together, may get.
  static const maxStrength = 0.32;

  /// With Reduced Flashing: dimmer, and no sudden onset.
  static const reducedStrength = 0.14;
  static const reducedAttack = 0.12;

  final List<_Pool> _pools = [];

  int get count => _pools.length;

  /// A short flash of light at [at] (gunfire, an impact).
  void add(
    Offset at,
    double radius,
    Color color, {
    double life = 0.16,
    double strength = 1,
  }) {
    if (_pools.length >= maxPools) _pools.removeAt(0);
    _pools.add(_Pool(at, radius, color, life, strength.clamp(0.0, 1.0)));
  }

  void clear() => _pools.clear();

  void update(double dt) {
    for (final p in _pools) {
      p.t += dt;
    }
    _pools.removeWhere((p) => p.t >= p.life);
  }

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
      sum += p.strength * envelope(p.t, p.life, reduced: reducedFlashing);
    }
    return math.min(cap, sum * cap);
  }

  void render(Canvas canvas, {bool reducedFlashing = false}) {
    if (_pools.isEmpty) return;
    final cap = reducedFlashing ? reducedStrength : maxStrength;
    // Overlapping pools share the cap instead of stacking up.
    var sum = 0.0;
    for (final p in _pools) {
      sum += p.strength * envelope(p.t, p.life, reduced: reducedFlashing);
    }
    final share = sum > 1 ? 1 / sum : 1.0;
    for (final p in _pools) {
      final a =
          cap *
          share *
          p.strength *
          envelope(p.t, p.life, reduced: reducedFlashing);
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

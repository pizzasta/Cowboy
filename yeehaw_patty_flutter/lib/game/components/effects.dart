import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'game_text.dart';
import '../motion.dart';

final _rng = math.Random();
double rand(double a, double b) => a + _rng.nextDouble() * (b - a);

/// Flying lettuce, pickles, cheese, crumbs and sparks, with gravity.
class Debris {
  Debris(
    this.image,
    this.x,
    this.y,
    this.size, {
    this.tint,
    required double speedMin,
    required double speedMax,
    double? life,
    double angleMin = 0.1 * math.pi,
    double angleMax = 0.9 * math.pi,
    this.bounceY,
    this.onBounce,
  }) : life = life ?? rand(0.8, 1.3),
       rotation = rand(0, math.pi * 2),
       spin = rand(-10, 10) {
    final angle = rand(angleMin, angleMax);
    final speed = rand(speedMin, speedMax);
    vx = math.cos(angle) * speed;
    vy = -math.sin(angle) * speed; // screen y goes down
  }

  ui.Image image;
  double x, y;
  double size;
  Color? tint;
  double vx = 0, vy = 0, rotation, spin, life;

  /// How heavy it feels: 0.5 = lettuce leaf (drifts, flutters, spins
  /// lazily), 1 = default, 1.6 = metal (drops fast, barely spins).
  double weight = 1;

  /// Sets the weight; heavier bits spin slower.
  void weigh(double w) {
    weight = w.isFinite ? w.clamp(0.25, 3.0).toDouble() : 1.0;
    spin /= weight;
  }

  /// Optional "ground" line: bounces off it (shell casings).
  double? bounceY;
  void Function(double x, double y)? onBounce;
  int _bounces = 0;

  void reset(
    ui.Image image,
    double x,
    double y,
    double size, {
    Color? tint,
    required double speedMin,
    required double speedMax,
    double? life,
    double angleMin = 0.1 * math.pi,
    double angleMax = 0.9 * math.pi,
    double? bounceY,
    void Function(double x, double y)? onBounce,
  }) {
    this.image = image;
    this.x = x;
    this.y = y;
    this.size = size;
    this.tint = tint;
    this.bounceY = bounceY;
    this.onBounce = onBounce;
    _bounces = 0;
    weight = 1;
    this.life = life ?? rand(0.8, 1.3);
    rotation = rand(0, math.pi * 2);
    spin = rand(-10, 10);
    final angle = rand(angleMin, angleMax);
    final speed = rand(speedMin, speedMax);
    vx = math.cos(angle) * speed;
    vy = -math.sin(angle) * speed;
  }

  bool update(double dt) {
    life -= dt;
    vy += 1100 * weight * dt;
    if (weight < 1) {
      // Light pieces catch the air: drag, a capped fall speed and a flutter.
      final drag = math.exp(-dt * 2.6 * (1 - weight));
      vx *= drag;
      vy = math.min(vy, 380 + 400 * weight);
      x +=
          math.sin(life * 9 + rotation) *
          60 *
          (1 - weight) *
          dt *
          MotionPrefs.scale;
      spin *= math.exp(-dt * (1 - weight) * 1.8);
    }
    x += vx * dt;
    y += vy * dt;
    rotation += spin * dt * MotionPrefs.scale;
    if (bounceY != null && y >= bounceY! && vy > 0) {
      y = bounceY!;
      if (_bounces < 3 && vy > 45) {
        final restitution = (0.30 + 0.12 * weight).clamp(0.32, 0.52);
        vy *= -restitution;
        vx *= weight < 1 ? 0.45 : 0.6;
        spin *= 0.5;
        _bounces++;
        onBounce?.call(x, y);
      } else {
        // Rest on the dirt instead of falling through after the last bounce.
        vy = 0;
        vx *= math.exp(-dt * 12);
        spin *= math.exp(-dt * 15);
      }
    }
    return life > 0;
  }

  void render(Canvas canvas) {
    final alpha = (life / 0.35).clamp(0.0, 1.0);
    final h = size * image.height / image.width;
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(rotation);
    final paint = Paint()..color = Color.fromRGBO(255, 255, 255, alpha);
    if (tint != null) {
      paint.colorFilter = ColorFilter.mode(
        tint!.withValues(alpha: 0.85),
        BlendMode.srcATop,
      );
    }
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromCenter(center: Offset.zero, width: size, height: h),
      paint,
    );
    canvas.restore();
  }
}

/// A condiment decal that pops onto the scene and fades.
class Splat {
  Splat(
    this.image,
    this.x,
    this.y,
    this.size, {
    this.tint,
    this.additive = false,
  }) : rotation = rand(0, math.pi * 2);
  ui.Image image;
  double x, y, size, rotation;
  Color? tint;
  bool additive;
  double age = 0;

  void reset(
    ui.Image image,
    double x,
    double y,
    double size, {
    Color? tint,
    bool additive = false,
  }) {
    this.image = image;
    this.x = x;
    this.y = y;
    this.size = size;
    this.tint = tint;
    this.additive = additive;
    rotation = rand(0, math.pi * 2);
    age = 0;
  }

  bool update(double dt) {
    age += dt;
    return age < 1.2; // gone after ~1.2s
  }

  void render(Canvas canvas) {
    // Impact: the sauce bursts out a touch past its size in ~70 ms and
    // settles back over the next ~110 ms (a liquid overshoot, not a pop).
    final grow = (age / 0.07).clamp(0.0, 1.0);
    final settle = ((age - 0.07) / 0.11).clamp(0.0, 1.0);
    final over = 0.06 * math.sin(math.pi * settle) * (1 - settle);
    final scale =
        1 - (0.65 * (1 - easeOutCubic(grow)) - over) * MotionPrefs.scale;
    // Fade eases out instead of a linear ramp, so it doesn't "switch off".
    final alpha = age < 0.6 ? 0.92 : 0.92 * (1 - easeInQuad((age - 0.6) / 0.6));
    final s = size * scale;
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(rotation);
    final paint = Paint()..color = Color.fromRGBO(255, 255, 255, alpha);
    if (tint != null) {
      paint.colorFilter = ColorFilter.mode(
        tint!.withValues(alpha: 0.85),
        BlendMode.srcATop,
      );
    }
    if (additive) paint.blendMode = BlendMode.plus;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromCenter(
        center: Offset.zero,
        width: s,
        height: s * image.height / image.width,
      ),
      paint,
    );
    canvas.restore();
  }
}

/// "+10", "CRACKED", "DENIED." floating up and fading.
class Popup {
  Popup(
    this.text,
    this.x,
    this.y, {
    this.color = const Color(0xFFFFFFFF),
    this.size = 24,
    this.font = GameText.western,
  });
  String text;
  double x, y, size;
  Color color;
  String font;
  double age = 0;

  void reset(
    String text,
    double x,
    double y, {
    Color color = const Color(0xFFFFFFFF),
    double size = 24,
    String font = GameText.western,
  }) {
    this.text = text;
    this.x = x;
    this.y = y;
    this.color = color;
    this.size = size;
    this.font = font;
    age = 0;
  }

  bool update(double dt) {
    age += dt;
    return age < 0.8;
  }

  void render(Canvas canvas) {
    final pop = 1 - 0.3 * (1 - easeOutCubic(age / 0.1)) * MotionPrefs.scale;
    final fade = ((age - 0.45) / 0.35).clamp(0.0, 1.0);
    final opacity = 1 - fade * fade * (3 - 2 * fade);
    canvas.save();
    canvas.translate(x, y - 64 * easeOutCubic(age / 0.8) * MotionPrefs.scale);
    canvas.scale(pop);
    GameText.draw(
      canvas,
      text,
      Offset.zero,
      size: size,
      color: color,
      font: font,
      opacity: opacity,
    );
    canvas.restore();
  }
}

/// Big centered banners ("HIGH NOON", "REALLY? A SALAD?").
class GameBanner {
  GameBanner(
    this.title, {
    this.subtitle,
    this.duration = 1.6,
    this.color = const Color(0xFFFFFFFF),
    this.size = 44,
    this.font = GameText.western,
    this.band,
    this.blink = false,
    this.yFraction = 0.4,
  });
  final String title;
  final String? subtitle;
  final double duration, size, yFraction;
  final Color color;
  final Color? band;
  final String font;
  final bool blink;
  double age = 0;

  /// Extra vertical offset (fraction of screen height) so this banner never
  /// lands on top of one already showing. Set once, when it first appears.
  double shift = 0;
  bool placed = false;
  double get y => yFraction + shift;

  bool update(double dt) {
    age += dt;
    return age < duration + 0.25;
  }

  /// Roughly the screen area the banner covers (its band, or its text).
  Rect area(Size screen) {
    final lines = '\n'.allMatches(title).length + 1;
    final h = size * 1.3 * lines + (subtitle == null ? 40 : 76);
    final center = Offset(screen.width / 2, screen.height * y);
    return Rect.fromCenter(
      center: center + Offset(0, subtitle == null ? 0 : 12),
      width: band != null ? screen.width : screen.width - 32,
      height: h,
    );
  }

  /// [see] < 1 fades the banner back so a target behind it stays visible.
  void render(Canvas canvas, Size screen, {double see = 1}) {
    var opacity = age < 0.15
        ? age / 0.15
        : (age > duration ? (1 - (age - duration) / 0.25) : 1.0);
    opacity *= see;
    if (blink) {
      opacity *= 0.35 + 0.65 * (0.5 + 0.5 * math.cos(age * math.pi * 2 / 0.36));
    }
    opacity = opacity.clamp(0.0, 1.0);
    final scale = age < 0.15 ? 0.7 + 2 * age : 1.0;
    final center = Offset(screen.width / 2, screen.height * y);
    if (band != null) {
      final lines = '\n'.allMatches(title).length + 1;
      final h = size * 1.3 * lines + (subtitle == null ? 40 : 76);
      canvas.drawRect(
        Rect.fromCenter(
          center: center + Offset(0, subtitle == null ? 0 : 12),
          width: screen.width,
          height: h,
        ),
        Paint()..color = band!.withValues(alpha: 0.88 * opacity),
      );
    }
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);
    GameText.draw(
      canvas,
      title,
      Offset(0, subtitle == null ? 0 : -14),
      size: size,
      color: color,
      font: font,
      opacity: opacity,
      maxWidth: screen.width - 32,
    );
    if (subtitle != null) {
      final lines = '\n'.allMatches(title).length + 1;
      GameText.draw(
        canvas,
        subtitle!,
        Offset(0, size * 0.6 * lines + 12),
        size: 17,
        font: GameText.deadpan,
        opacity: opacity,
        maxWidth: screen.width - 32,
      );
    }
    canvas.restore();
  }
}

class Tracer {
  Tracer(
    this.from,
    this.to,
    this.color,
    this.width, {
    this.sag = 0,
    this.life = 0.09,
  });
  Offset from, to;
  Color color;
  double width;

  /// Gravity droop (the Mustard Repeater's messy squeeze-bottle arcs).
  double sag;
  double life;
  double age = 0;
  void reset(
    Offset from,
    Offset to,
    Color color,
    double width, {
    double sag = 0,
    double life = 0.09,
  }) {
    this.from = from;
    this.to = to;
    this.color = color;
    this.width = width;
    this.sag = sag;
    this.life = life;
    age = 0;
  }

  bool update(double dt) => (age += dt) < life;
  void render(Canvas canvas) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.85 * (1 - age / life))
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    if (sag == 0) {
      canvas.drawLine(from, to, paint);
      return;
    }
    final mid = Offset(
      (from.dx + to.dx) / 2,
      (from.dy + to.dy) / 2 + sag * (1 + age * 6),
    );
    canvas.drawPath(
      Path()
        ..moveTo(from.dx, from.dy)
        ..quadraticBezierTo(mid.dx, mid.dy, to.dx, to.dy),
      paint,
    );
  }
}

/// A sauce stain on the scenery: it slides down, stretches into a drip and
/// fades over a few seconds. Stains only go where there is scenery to catch
/// them (never open sky), and a stain on a prop goes when the prop does.
class Stain {
  Stain(this.image, this.x, this.y, this.size, this.color, {this.detached})
    : rotation = rand(0, math.pi * 2);
  final ui.Image image;
  final double x, y, size, rotation;
  final Color color;

  /// True once whatever the stain sits on has broken or fallen away.
  final bool Function()? detached;
  double age = 0;
  static const lifetime = 4.5;

  /// After hours: splatters glow softly (a steady glow, never a flash).
  static bool glow = false;
  static bool glowSoft = true;

  bool update(double dt) {
    age += dt;
    // Its prop is gone: skip straight to a quick fade instead of hanging in
    // mid-air where the prop used to be.
    if (detached?.call() ?? false) {
      age = math.max(age, lifetime * 0.7) + dt * 3;
    }
    return age < lifetime;
  }

  /// The condiment's colour, turned fluorescent.
  Color get _neon {
    final h = HSLColor.fromColor(color);
    return h.withSaturation(1).withLightness(0.62).toColor();
  }

  void render(Canvas canvas) {
    final t = (age / lifetime).clamp(0.0, 1.0);
    final alpha = (t < 0.7 ? 0.75 : 0.75 * (1 - (t - 0.7) / 0.3)).clamp(
      0.0,
      1.0,
    );
    if (glow) {
      canvas.drawCircle(
        Offset(x, y + 6),
        size * 0.55,
        Paint()
          ..color = _neon.withValues(alpha: 0.22 * alpha)
          ..maskFilter = glowSoft
              ? MaskFilter.blur(BlurStyle.normal, size * 0.25)
              : null,
      );
    }
    // Viscous runoff starts slowly, then settles as the stain dries.
    final runoff = t * t * (3 - 2 * t);
    final slide = 34 * runoff * MotionPrefs.scale;
    final drip = size * 0.9 * easeOutCubic(age / 4) * MotionPrefs.scale;
    canvas.drawLine(
      Offset(x, y),
      Offset(x, y + slide + drip),
      Paint()
        ..color = color.withValues(alpha: alpha * 0.85)
        ..strokeWidth = size * 0.09
        ..strokeCap = StrokeCap.round,
    );
    canvas.save();
    canvas.translate(x, y + slide);
    // Stretch in world-space gravity direction, not the decal's rotation.
    canvas.scale(1, 1 + 0.35 * runoff * MotionPrefs.scale);
    canvas.rotate(rotation);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromCenter(
        center: Offset.zero,
        width: size,
        height: size * image.height / image.width,
      ),
      Paint()
        ..color = Color.fromRGBO(255, 255, 255, alpha)
        ..colorFilter = glow
            ? ColorFilter.mode(_neon.withValues(alpha: 0.55), BlendMode.srcATop)
            : null,
    );
    canvas.restore();
  }
}

/// Wind-blown litter (receipts, loose fries, paper bags) tumbling across the road.
class Scrap {
  Scrap(this.image, this.x, this.y, this.size, this.vx) : phase = rand(0, 6);
  final ui.Image image;
  double x, y;
  final double size, vx, phase;
  double age = 0, rotation = 0;

  bool update(double dt, double screenW) {
    age += dt;
    final gust = 1 + 0.2 * math.sin(age * 3 + phase);
    x += vx * dt * gust;
    rotation += vx.sign * dt * (2.4 + 1.6 * gust) * MotionPrefs.scale;
    return x > -size * 2 && x < screenW + size * 2;
  }

  void render(Canvas canvas) {
    final lift = 0.5 - 0.5 * math.cos(age * 12 + phase);
    final hop =
        lift *
        (4 + 6 * (0.5 + 0.5 * math.sin(age * 1.7 + phase))) *
        MotionPrefs.scale;
    canvas.save();
    canvas.translate(x, y - hop);
    canvas.rotate(rotation);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromCenter(
        center: Offset.zero,
        width: size,
        height: size * image.height / image.width,
      ),
      Paint()..color = const Color(0xE6FFFFFF),
    );
    canvas.restore();
  }
}

/// A lost life: the hat flies off Patty's head to its HUD slot, gets bitten,
/// and crumbles to dust.
class HatFlight {
  HatFlight(this.from, this.to);
  final Offset from, to;
  double age = 0;
  static const flight = 0.6, chomp = 0.35;
  bool get landed => age >= flight;
  bool update(double dt) => (age += dt) < flight + chomp;
}

class MuzzleFlash {
  MuzzleFlash(this.image, this.at, this.size, this.color)
    : rotation = rand(0, math.pi * 2);
  ui.Image image;
  Offset at;
  double size, rotation;
  Color color;
  double age = 0;
  void reset(ui.Image image, Offset at, double size, Color color) {
    this.image = image;
    this.at = at;
    this.size = size;
    this.color = color;
    age = 0;
    rotation = rand(0, math.pi * 2);
  }

  bool update(double dt) => (age += dt) < 0.09;
  void render(Canvas canvas) {
    final t = age / 0.09;
    final s = size * (0.5 + 0.65 * t);
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(rotation);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromCenter(center: Offset.zero, width: s, height: s),
      Paint()
        ..blendMode = BlendMode.plus
        ..colorFilter = ColorFilter.mode(
          color.withValues(alpha: (1 - t).clamp(0.0, 1.0)),
          BlendMode.modulate,
        ),
    );
    canvas.restore();
  }
}

/// A glob of ranch on the camera lens. Scrubbing lowers its opacity and
/// leaves translucent smudge streaks behind.
class RanchGlob {
  RanchGlob(this.x, this.y, this.size) : rotation = rand(0, math.pi * 2);
  final double x, y, size, rotation;
  double opacity = 0.97;
  double age = 0;
  bool wiped = false;
  bool contains(Offset p) => (p - Offset(x, y)).distance < size * 0.42;
}

class Smudge {
  Smudge(this.from, this.to, this.width);
  final Offset from, to;
  final double width;
  double life = 2.2;
}

/// Ambient desert dust drifting left to right.
class Dust {
  Dust(Size screen, {required this.near}) {
    reset(screen, initial: true);
  }
  final bool near;
  double x = 0, y = 0, vx = 0, size = 0, alpha = 0;
  double _phase = 0, _age = 0;

  void reset(Size screen, {bool initial = false}) {
    _phase = rand(0, math.pi * 2);
    _age = 0;
    x = initial ? rand(0, screen.width) : -20;
    y = rand(0, screen.height);
    vx = near ? rand(60, 120) : rand(15, 55);
    size = near ? rand(30, 60) : rand(4, 12);
    alpha = near ? rand(0.05, 0.12) : rand(0.12, 0.4);
  }

  void update(double dt, Size screen) {
    _age += dt;
    x += vx * dt * (1 + 0.12 * math.sin(_age * 0.8 + _phase));
    y += math.sin(_age * 1.3 + _phase) * 6 * dt * MotionPrefs.scale;
    if (x > screen.width + 40) reset(screen);
  }
}

/// What a broken prop leaves on the ground: splinters, glass, rusty metal or
/// cactus chunks. It stays a while (the damage is still there when you look
/// back), then fades. Glass catches the light with a small, slow glint.
class Rubble {
  Rubble(this.image, this.x, this.y, this.size, {this.tint, this.glint = false})
    : rotation = rand(0, math.pi * 2),
      phase = rand(0, 6.28);
  final ui.Image image;
  final double x, y, size, rotation, phase;
  final Color? tint;
  final bool glint;
  double age = 0;
  static const lifetime = 12.0;

  bool update(double dt) => (age += dt) < lifetime;

  double get alpha {
    final left = lifetime - age;
    return (left < 2 ? left / 2 : 1.0).clamp(0.0, 1.0) *
        (age < 0.25 ? age / 0.25 : 1.0);
  }

  void render(Canvas canvas, {bool reducedFlashing = false}) {
    final a = alpha;
    if (a <= 0) return;
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(rotation);
    canvas.scale(1, 0.6); // lying flat on the ground
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromCenter(
        center: Offset.zero,
        width: size,
        height: size * image.height / image.width,
      ),
      Paint()
        ..color = Color.fromRGBO(255, 255, 255, 0.9 * a)
        ..colorFilter = tint == null
            ? null
            : ColorFilter.mode(tint!, BlendMode.modulate),
    );
    canvas.restore();
    if (!glint) return;
    // A slow glint now and then; a faint steady one with Reduced Flashing.
    final g = reducedFlashing
        ? 0.25
        : math.max(0.0, math.sin(age * 1.1 + phase) - 0.9) * 10;
    if (g <= 0.01) return;
    final r = size * 0.22;
    final p = Paint()
      ..color = Color.fromRGBO(255, 255, 255, 0.8 * g * a)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(x - r, y), Offset(x + r, y), p);
    canvas.drawLine(Offset(x, y - r), Offset(x, y + r), p);
  }
}

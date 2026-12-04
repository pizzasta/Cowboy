import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart';

import '../motion.dart';

/// Everything you can (or should not) shoot.
enum TargetKind {
  classic,
  doubleBacon,
  curlyFry,
  salad,
  ranch,
  tumbleweed,
  ghostPepper,
  boss,
  customer,
  debris,
  iceCreamMachine,
  unplugSwitch,

  /// Slider Stampede: a takeout box that pops open into 3 fast mini sliders.
  sliderBox,
  miniSlider,

  /// The 99¢ Special: small, quick, and worth bonus Greasy Gold.
  ninetyNine;

  /// Things that count as "burgers" for stats, combos and autofire.
  bool get isBurger =>
      this == classic ||
      this == doubleBacon ||
      this == boss ||
      this == miniSlider ||
      this == ninetyNine;

  /// (points, Greasy Gold)
  (int, int) get reward => switch (this) {
    TargetKind.classic => (10, 1),
    TargetKind.doubleBacon => (25, 3),
    TargetKind.curlyFry => (50, 5),
    TargetKind.tumbleweed => (15, 2),
    TargetKind.ghostPepper => (50, 5),
    TargetKind.boss => (250, 15),
    TargetKind.debris => (5, 0),
    TargetKind.unplugSwitch => (150, 10),
    TargetKind.ranch => (10, 1),
    TargetKind.sliderBox => (5, 1),
    TargetKind.miniSlider => (10, 1),
    TargetKind.ninetyNine => (20, 1),
    TargetKind.salad ||
    TargetKind.customer ||
    TargetKind.iceCreamMachine => (0, 0),
  };
}

enum Motion {
  /// Charges down the dusty road from the horizon toward Patty.
  road,

  /// Lobbed on a ballistic arc that lands on Patty.
  lob,

  /// Flies straight across the screen with a wobble.
  zip,

  /// Storms back and forth (the Angry Customer, offended salads).
  patrol,

  /// Sits in one spot after dropping in (ice cream machine + switch).
  fixed,
}

enum DeathStyle {
  pop,
  fling,
  wilt,
  fade,

  /// The defeated sprite slumps, drops and fades (X eyes, tongue out).
  slump,

  /// The takeout box lid swings open, then the box fades.
  boxOpen,
}

class Target {
  Target({
    required this.kind,
    required this.motion,
    required this.asset,
    required this.baseWidth,
    required this.baseHeight,
    this.hp = 1,
  }) : maxHp = hp;

  final TargetKind kind;
  final Motion motion;
  String asset; // what it's wearing right now (fever mode re-skins)
  late String lookAsset = asset; // what it normally wears
  final double baseWidth;
  final double baseHeight;
  int hp;
  final int maxHp;

  double x = 0, y = 0;
  double scale = 1;
  double rotation = 0;
  double alpha = 1;
  double age = 0;
  bool dead = false;
  bool cracked = false;
  bool leaving = false;

  // Road
  double startX = 0, endX = 0, duration = 4, progress = 0, minScale = 0.32;
  // Lob / patrol
  double vx = 0, vy = 0, gravity = 0, spin = 0;
  // Zip / patrol / fixed
  double speed = 0, baseY = 0, amplitude = 0, frequency = 0;
  double dropHeight = 0;

  // Fever swirl
  final double swirlPhase = math.Random().nextDouble() * math.pi * 2;
  double swirlX = 0, swirlY = 0;

  // Look
  Color? tint;
  double tintAmount = 0;

  /// Seconds left under a Mustard Repeater splash (moves slower).
  double mustard = 0;
  double flash = 0; // white hit-flash, decays
  double lastFlashAt = -100; // game time of the last hit-flash
  double freeze = 0; // hit-stop: motion pauses for a few frames
  double squash = 1; // vertical squash (Double Bacon stomp)

  // ---- Animation (visual only; hit boxes use x/y/scale) ----
  /// Personal timing offsets so a crowd never moves in lockstep.
  final double gaitPhase = _rng.nextDouble();
  final double gaitRate = 0.88 + _rng.nextDouble() * 0.24;

  /// Gait stretch (vertical scale, volume-preserving) and extra tilt.
  double poseStretch = 1, poseTilt = 0;

  /// Height above the ground this frame (px), for the contact shadow.
  double poseLift = 0;

  /// The Pickle Taunt's little hop (px, visual only).
  double hopY = 0;

  /// Run one's single salad: drawn big, slow and gross, under a spotlight.
  bool theSalad = false;

  /// Directional knock-back from a hit that didn't kill it (px), settles
  /// on a spring.
  final Spring knock = Spring(stiffness: 320, damping: 18);

  /// Wobble after a hit (radians), also a spring.
  final Spring wobble = Spring(stiffness: 220, damping: 13);

  /// Kick it away from where the shot came from.
  void hitReact(double fromX, {double strength = 1}) {
    final dir = x >= fromX ? 1.0 : -1.0;
    final heavy = kind == TargetKind.doubleBacon || kind == TargetKind.boss;
    final k = strength * MotionPrefs.scale * (heavy ? 0.45 : 1);
    knock.impulse(dir * 420 * k);
    wobble.impulse(dir * 7 * k);
    // Limit accumulated angular energy during rapid hits. Translation is
    // unchanged so the existing visible-center hit testing stays aligned.
    final spinLimit = (heavy ? 5.0 : 9.0) * MotionPrefs.scale;
    wobble.velocity = wobble.velocity.clamp(-spinLimit, spinLimit).toDouble();
  }

  static final _rng = math.Random();

  /// Readability halo behind every live target (0 = off, 1 = full), set by
  /// the game per backdrop so burgers pop off busy art like the County Fair.
  static double halo = 0;
  static Color haloColor = const Color(0xFF1A0E06);

  /// Soft (blurred) halo; off on low-power devices, where it's a crisp rim.
  static bool haloSoft = true;

  /// A thin light "sticker" outline (0 = off, 1 = full), set by the game as
  /// the light drops, so a brown burger never sinks into a dusk painting.
  /// Salads get their own colour, so the two never read alike.
  static double rim = 0;
  static double rimWidth = 1.4;
  static Color rimColor = const Color(0xFFFFF1CF);
  static Color rimSaladColor = const Color(0xFF8DFF7A);

  /// What it is at a glance: the thing you must NOT shoot.
  bool get isSaladLike => kind == TargetKind.salad;
  double z = 0;

  // Unplug switch
  int tapsTaken = 0;

  // Pickle Taunt (classic burgers, near the top of their arc)
  bool taunting = false;
  bool tauntUsed = false;
  double tauntT = 0;

  /// Optional toothpick flag stuck in the bun (e.g. "99¢").
  String? flag;

  // ---- The extended story's place mechanics (one per location) ----
  /// Motel: riding a pool float. The first hit pops the float.
  bool floatie = false;

  /// Mothership, zero gravity: sways and bobs on a steady sine (Waves 28+).
  bool zeroG = false;

  /// Area 57: stops at the security scanner (road progress) for a beat.
  double scanAt = -1;
  double scanHold = 0;
  bool scanned = false;

  /// Which Slider Stampede box a mini slider came out of.
  int group = 0;

  // Death animation
  DeathStyle? deathStyle;
  double deathT = 0;
  double flingDir = 1;

  double get radius => (baseWidth + baseHeight) / 4 * scale;
  bool get finished => dead && (deathStyle == null || deathT >= _deathLength);
  double get _deathLength => switch (deathStyle) {
    DeathStyle.pop => 0.12,
    DeathStyle.fling => 0.55,
    DeathStyle.wilt => 0.6,
    DeathStyle.fade => 0.5,
    DeathStyle.slump => 0.85,
    DeathStyle.boxOpen => 0.55,
    null => 0,
  };

  void kill([DeathStyle style = DeathStyle.pop]) {
    dead = true;
    deathStyle = style;
    deathT = 0;
  }

  void updateDeath(double dt) {
    if (deathStyle == null) return;
    deathT += dt;
  }

  /// Advances the cosmetic springs (call every frame, even when frozen).
  void updateAnimation(double dt) {
    knock.update(dt);
    wobble.update(dt);
  }

  void render(Canvas canvas, ui.Image image) {
    var drawScale = scale;
    var drawAlpha = alpha;
    var dx = x + swirlX + (dead ? 0 : knock.value), dy = y + swirlY - hopY;
    var rot = rotation + (dead ? 0 : poseTilt + wobble.value);
    var scaleY = squash * (dead ? 1 : poseStretch);
    var scaleX = dead ? 1.0 : 1 / math.sqrt(poseStretch);
    if (dead && deathStyle != null) {
      final t = (deathT / _deathLength).clamp(0.0, 1.0);
      switch (deathStyle!) {
        case DeathStyle.pop:
          // A short impact pulse, then collapse instead of ballooning.
          final pulse = math.sin(math.pi * t);
          drawScale *= 1 + (0.09 * pulse - 0.12 * t) * MotionPrefs.scale;
          drawAlpha *= 1 - t * t;
        case DeathStyle.fling:
          // Ballistic arc: fast launch, gravity pulls the body back down.
          final motion = MotionPrefs.scale;
          dx += flingDir * 420 * t * motion;
          dy += (-420 * t + 300 * t * t) * motion;
          rot += flingDir * -6 * t * motion;
          drawAlpha *= 1 - t * t;
        case DeathStyle.wilt:
          // Sags (at most 12%, never a pancake), tips over and drops under
          // gravity, easing out rather than sliding at a constant rate.
          final sag = 1 - (1 - t) * (1 - t); // ease-out
          scaleY = 1 - 0.12 * sag * MotionPrefs.scale;
          scaleX = 1 / math.sqrt(scaleY); // keeps its volume as it sags
          dy += 70 * t * t;
          rot += 0.5 * sag * flingDir;
          drawAlpha *= 1 - t * t;
        case DeathStyle.fade:
          drawAlpha *= 1 - t;
        case DeathStyle.slump:
          dy += 90 * t * t;
          rot *= 1 - t;
          drawAlpha *= t < 0.55 ? 1 : 1 - (t - 0.55) / 0.45;
        case DeathStyle.boxOpen:
          drawAlpha *= t < 0.6 ? 1 : 1 - (t - 0.6) / 0.4;
      }
    }
    if (drawAlpha <= 0.01) return;

    final w = baseWidth * drawScale * scaleX;
    final h = baseHeight * drawScale * scaleY;
    canvas.save();
    // Squash and stretch pivot on the bottom edge so it reads as weight
    // landing, not the sprite shrinking toward its middle.
    canvas.translate(dx, dy + baseHeight * drawScale * (1 - scaleY) / 2);
    if (rot != 0) canvas.rotate(rot);
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(255, 255, 255, drawAlpha);
    if (flash > 0) {
      paint.colorFilter = ColorFilter.mode(
        Color.fromRGBO(255, 255, 255, (flash * 0.8).clamp(0.0, 0.8)),
        BlendMode.srcATop,
      );
    } else if (tint != null && tintAmount > 0) {
      paint.colorFilter = ColorFilter.mode(
        tint!.withValues(alpha: tintAmount),
        BlendMode.srcATop,
      );
    }
    if (halo > 0 && !dead && kind != TargetKind.iceCreamMachine) {
      final rim = Paint()
        ..filterQuality = FilterQuality.low
        ..colorFilter = ColorFilter.mode(
          haloColor.withValues(alpha: (0.55 * halo * drawAlpha).clamp(0, 1)),
          BlendMode.srcIn,
        );
      if (haloSoft) {
        rim.maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          math.max(2.0, w * 0.035),
        );
      }
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Rect.fromCenter(center: Offset.zero, width: w * 1.08, height: h * 1.08),
        rim,
      );
    }
    if (rim > 0 && !dead && kind != TargetKind.iceCreamMachine) {
      final colour = isSaladLike ? rimSaladColor : rimColor;
      final edge = Paint()
        ..filterQuality = FilterQuality.low
        ..colorFilter = ColorFilter.mode(
          colour.withValues(alpha: (rim * drawAlpha).clamp(0.0, 1.0)),
          BlendMode.srcIn,
        );
      final src = Rect.fromLTWH(
        0,
        0,
        image.width.toDouble(),
        image.height.toDouble(),
      );
      final r = rimWidth;
      // Four nudged silhouettes make an even outline; eight when it's thick.
      final steps = r > 2 ? 8 : 4;
      for (var i = 0; i < steps; i++) {
        final a = i * 2 * math.pi / steps;
        canvas.drawImageRect(
          image,
          src,
          Rect.fromCenter(
            center: Offset(math.cos(a) * r, math.sin(a) * r),
            width: w,
            height: h,
          ),
          edge,
        );
      }
    }
    if (deathStyle == DeathStyle.boxOpen) {
      _drawOpeningBox(canvas, image, w, h, paint);
    } else {
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Rect.fromCenter(center: Offset.zero, width: w, height: h),
        paint,
      );
    }
    if (flag != null && !dead) _drawFlag(canvas, flag!, w, h, drawAlpha);
    if (floatie && !dead) _drawFloat(canvas, w, h, drawAlpha);
    canvas.restore();
  }

  /// The Motel's pool float: a striped pink donut around the burger's
  /// middle (front half only, so the burger sits inside it).
  void _drawFloat(Canvas canvas, double w, double h, double a) {
    final ring = Rect.fromCenter(
      center: Offset(0, h * 0.18),
      width: w * 1.12,
      height: h * 0.42,
    );
    final tube = math.max(3.0, h * 0.11);
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = tube + 3
      ..color = Color.fromRGBO(74, 46, 32, a);
    final pink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = tube
      ..color = Color.fromRGBO(255, 128, 176, a);
    final stripe = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = tube
      ..color = Color.fromRGBO(255, 246, 236, a);
    // The front half of the ring (0..pi is the lower arc).
    canvas.drawArc(ring, 0, math.pi, false, ink);
    canvas.drawArc(ring, 0, math.pi, false, pink);
    for (var i = 0; i < 3; i++) {
      canvas.drawArc(ring, 0.35 + i * 0.95, 0.28, false, stripe);
    }
  }

  /// The closed box split in two: the lid (top 40%) swings open on its back hinge.
  void _drawOpeningBox(
    Canvas canvas,
    ui.Image image,
    double w,
    double h,
    Paint paint,
  ) {
    final iw = image.width.toDouble(), ih = image.height.toDouble();
    const lidFrac = 0.42;
    final open = Curves.easeOutBack.transform((deathT / 0.25).clamp(0.0, 1.0));
    // Body
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, ih * lidFrac, iw, ih * (1 - lidFrac)),
      Rect.fromLTWH(-w / 2, -h / 2 + h * lidFrac, w, h * (1 - lidFrac)),
      paint,
    );
    // Lid, hinged at its back-right corner
    canvas.save();
    canvas.translate(w / 2, -h / 2 + h * lidFrac);
    canvas.rotate(open * 1.9); // the free end swings up and back
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, iw, ih * lidFrac),
      Rect.fromLTWH(-w, -h * lidFrac, w, h * lidFrac),
      paint,
    );
    canvas.restore();
  }

  static final Map<String, TextPainter> _flagText = {};

  /// A toothpick through the top bun with a little paper flag.
  void _drawFlag(Canvas canvas, String text, double w, double h, double alpha) {
    final tp = _flagText.putIfAbsent(text, () {
      return TextPainter(
        text: TextSpan(
          text: text,
          style: const TextStyle(
            fontFamily: 'Rye',
            fontSize: 13,
            color: Color(0xFFB80F0A),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    });
    final base = Offset(w * 0.12, -h * 0.38);
    final top = base + Offset(w * 0.06, -h * 0.55);
    canvas.drawLine(
      base,
      top,
      Paint()
        ..color = Color.fromRGBO(222, 196, 140, alpha)
        ..strokeWidth = 2.2,
    );
    final rect = Rect.fromLTWH(top.dx, top.dy, tp.width + 10, tp.height + 4);
    canvas.drawRect(
      rect,
      Paint()..color = Color.fromRGBO(250, 244, 228, alpha),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Color.fromRGBO(120, 90, 50, alpha),
    );
    tp.paint(canvas, top + const Offset(5, 2));
  }
}

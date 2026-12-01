import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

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
  unplugSwitch;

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

enum DeathStyle { pop, fling, wilt, fade }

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
  double flash = 0; // white hit-flash, decays
  double freeze = 0; // hit-stop: motion pauses for a few frames
  double squash = 1; // vertical squash (Double Bacon stomp)
  double z = 0;

  // Unplug switch
  int tapsTaken = 0;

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

  void render(Canvas canvas, ui.Image image) {
    var drawScale = scale;
    var drawAlpha = alpha;
    var dx = x + swirlX, dy = y + swirlY;
    var rot = rotation;
    var scaleY = squash;
    if (dead && deathStyle != null) {
      final t = (deathT / _deathLength).clamp(0.0, 1.0);
      switch (deathStyle!) {
        case DeathStyle.pop:
          drawScale *= 1 + 0.3 * t;
          drawAlpha *= 1 - t;
        case DeathStyle.fling:
          dx += flingDir * 420 * t;
          dy -= 300 * t;
          rot += flingDir * -10 * t;
          drawAlpha *= 1 - t;
        case DeathStyle.wilt:
          scaleY = 1 - 0.45 * t;
          dy += 40 * t;
          rot += 0.4 * t;
          drawAlpha *= 1 - t;
        case DeathStyle.fade:
          drawAlpha *= 1 - t;
      }
    }
    if (drawAlpha <= 0.01) return;

    final w = baseWidth * drawScale;
    final h = baseHeight * drawScale * scaleY;
    canvas.save();
    canvas.translate(dx, dy);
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
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      paint,
    );
    canvas.restore();
  }
}

// The world going on behind the fight.
//
// Everything here is background: it is drawn under the backdrop's dimming
// (so it never competes with a burger), it can't be shot, and it never
// changes the pace. Each location has its own life, anchored to its
// painting so it lines up on every screen:
//
// - Drive-Thru: drifting cloud wisps, a windmill on the horizon, vultures
//   circling, a tumbleweed rolling along the far desert, a car or two.
// - Gas station: clouds, traffic on the highway behind the station, the
//   neon sign breathing, a dust devil out in the desert.
// - County fair: clouds, the Ferris wheel's lights chasing round, balloons
//   that got away. After hours, the wheel glows and so do the balloons.
//
// And now and then, for players who look up: a rare sight (see [Sight]).

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show HSVColor;

import 'interactive_props.dart';
import 'lighting.dart';

/// Rare, harmless things in the far background, one at a time.
enum Sight {
  bigfoot(Location.fastFoodRestaurant, 'Bigfoot, with a soda'),
  tumbleweedChase(Location.fastFoodRestaurant, 'A very large tumbleweed'),
  pickleTruck(Location.gasStation, 'The pickle delivery'),
  lawnmower(Location.gasStation, 'A cowboy on a lawnmower'),
  catBalloon(Location.countyFair, 'The Alvie balloon'),
  cowBalloon(Location.countyFair, 'A Linda balloon');

  const Sight(this.location, this.title);
  final Location location;
  final String title;
}

typedef ArtLookup = Image? Function(String name);

class _Cloud {
  _Cloud(this.sprite, this.x, this.y, this.width, this.speed, this.alpha);
  final int sprite;
  double x; // backdrop widths
  final double y, width, speed, alpha;
}

/// Something crossing the far background (a car, a tumbleweed, a sight).
class _Crosser {
  _Crosser(this.kind, this.dir, this.speed, this.y, {this.sight});
  final String kind;
  final int dir; // 1: left to right
  final double speed; // backdrop widths per second
  final double y;
  final Sight? sight;
  double t = 0;
  double get x => dir > 0 ? -0.08 + t * speed : 1.08 - t * speed;
  bool get done => t * speed > 1.16;
  bool reported = false;
}

class _Balloon {
  _Balloon(this.x, this.color, this.sway);
  double x, y = 0.62, t = 0;
  final Color color;
  final double sway;
  bool get done => y < -0.05;
}

class Ambience {
  Ambience({math.Random? rng}) : _rng = rng ?? math.Random();
  final math.Random _rng;

  Location location = Location.fastFoodRestaurant;
  bool afterHours = false;
  double _t = 0;
  final List<_Cloud> _clouds = [];
  final List<_Crosser> _crossers = [];
  final List<_Balloon> _balloons = [];
  double _carIn = 6, _weedIn = 4, _balloonIn = 3, _devilIn = 12;
  double _devil = 0; // seconds left of the dust devil
  double _devilX = 0.86;
  double _windmill = 0, _wheel = 0;

  /// The rare sight crossing right now, if any.
  Sight? get sight {
    for (final c in _crossers) {
      if (c.sight != null) return c.sight;
    }
    return null;
  }

  /// Called once per sight, as it reaches the middle of the screen.
  void Function(Sight sight)? onSightSeen;

  static const everydayBalloons = false;

  /// The game's effects tier (0 low-power .. 2 full): the extras drop out
  /// first when a device is struggling; the traffic and sights stay.
  int quality = 2;

  /// A new location (or time of day): its own sky and traffic.
  void enter(Location where, {required bool afterHours}) {
    if (where == location &&
        afterHours == this.afterHours &&
        _clouds.isNotEmpty) {
      return;
    }
    location = where;
    this.afterHours = afterHours;
    _crossers.clear();
    _balloons.clear();
    _clouds.clear();
    final (count, top, bottom) = switch (where) {
      Location.fastFoodRestaurant => (3, 0.12, 0.42),
      Location.gasStation => (4, 0.05, 0.3),
      Location.countyFair => afterHours ? (2, 0.04, 0.14) : (3, 0.03, 0.18),
      // Outdoors in the expansion: a little desert sky above the buildings.
      Location.motel => (3, 0.03, 0.12),
      Location.area57 => (3, 0.03, 0.1),
      // Indoors: no sky, no clouds.
      Location.grocery ||
      Location.factory ||
      Location.corporate ||
      Location.mothership => (0, 0.0, 0.0),
    };
    for (var i = 0; i < count; i++) {
      _clouds.add(
        _Cloud(
          i % 3,
          _rng.nextDouble() * 1.4 - 0.3,
          top + (bottom - top) * (i + _rng.nextDouble() * 0.6) / count,
          0.34 + _rng.nextDouble() * 0.22,
          0.004 + _rng.nextDouble() * 0.006,
          0.5 + _rng.nextDouble() * 0.4,
        ),
      );
    }
  }

  /// Sends a rare sight across, if this location has one (unseen ones first).
  /// Returns what it sent.
  Sight? sendSight({Set<Sight> seen = const {}}) {
    if (sight != null) return null;
    final here = Sight.values.where((s) => s.location == location).toList();
    if (here.isEmpty) return null;
    final fresh = here.where((s) => !seen.contains(s)).toList();
    final pick = (fresh.isNotEmpty
        ? fresh
        : here)[_rng.nextInt((fresh.isNotEmpty ? fresh : here).length)];
    final (speed, y) = switch (pick) {
      Sight.bigfoot => (0.06, 0.703),
      Sight.tumbleweedChase => (0.09, 0.712),
      Sight.pickleTruck => (0.085, 0.47),
      Sight.lawnmower => (0.035, 0.47),
      Sight.catBalloon => (0.03, afterHours ? 0.1 : 0.12),
      Sight.cowBalloon => (0.032, afterHours ? 0.08 : 0.1),
    };
    _crossers.add(
      _Crosser('sight', _rng.nextBool() ? 1 : -1, speed, y, sight: pick),
    );
    return pick;
  }

  void update(double dt, {double motion = 1}) {
    _t += dt;
    final m = motion.clamp(0.0, 1.0);
    for (final c in _clouds) {
      c.x += c.speed * dt * (0.4 + 0.6 * m);
      if (c.x > 1.25) c.x = -0.3 - c.width;
    }
    _windmill += dt * (1.1 + 0.7 * math.sin(_t * 0.13)) * (0.3 + 0.7 * m);
    _wheel += dt * 0.07 * (0.3 + 0.7 * m);
    for (final c in _crossers) {
      c.t += dt;
      if (c.sight != null && !c.reported && c.x > 0.35 && c.x < 0.65) {
        c.reported = true;
        onSightSeen?.call(c.sight!);
      }
    }
    _crossers.removeWhere((c) => c.done);
    for (final b in _balloons) {
      b.t += dt;
      b.y -= dt * 0.028;
      b.x += math.sin(b.t * 0.9 + b.sway) * dt * 0.01;
    }
    _balloons.removeWhere((b) => b.done);
    final busy = _crossers.length >= 2;
    // A car now and then (not while a sight is crossing: one thing at once).
    if ((location == Location.fastFoodRestaurant ||
            location == Location.gasStation) &&
        sight == null) {
      _carIn -= dt;
      if (_carIn <= 0 && !busy) {
        _carIn = 14 + _rng.nextDouble() * 22;
        _crossers.add(
          _Crosser(
            'car',
            _rng.nextBool() ? 1 : -1,
            0.07 + _rng.nextDouble() * 0.05,
            location == Location.gasStation ? 0.472 : 0.702,
          ),
        );
      }
    }
    if (location == Location.fastFoodRestaurant && sight == null) {
      _weedIn -= dt;
      if (_weedIn <= 0 && !busy) {
        _weedIn = 16 + _rng.nextDouble() * 20;
        _crossers.add(
          _Crosser('weed', 1, 0.045 + _rng.nextDouble() * 0.02, 0.735),
        );
      }
    }
    if (location == Location.gasStation) {
      if (_devil > 0) {
        _devil -= dt;
        _devilX += dt * 0.006;
      } else {
        _devilIn -= dt;
        if (_devilIn <= 0) {
          _devilIn = 26 + _rng.nextDouble() * 20;
          _devil = 9;
          _devilX = 0.8 + _rng.nextDouble() * 0.08;
        }
      }
    }
    // Everyday balloons are off: they were round, bright and in the sky the
    // burgers fly through. Only the rare balloon sights still rise.
    if (location == Location.countyFair && Ambience.everydayBalloons) {
      _balloonIn -= dt;
      if (_balloonIn <= 0 && _balloons.length < 2) {
        _balloonIn = 9 + _rng.nextDouble() * 12;
        const colors = [
          Color(0xFFE2412E),
          Color(0xFF3E7FD6),
          Color(0xFFF2C230),
          Color(0xFF4FB35A),
          Color(0xFFE867A8),
        ];
        _balloons.add(
          _Balloon(
            0.15 + _rng.nextDouble() * 0.7,
            colors[_rng.nextInt(colors.length)],
            _rng.nextDouble() * 6,
          ),
        );
      }
    }
  }

  static Offset _at(Rect bg, double x, double y) =>
      Offset(bg.left + x * bg.width, bg.top + y * bg.height);

  /// The sky layer: clouds (it moves least with the camera).
  void renderSky(Canvas canvas, Rect bg, ArtLookup art) {
    if (quality == 0) return;
    final tint = switch (location) {
      Location.fastFoodRestaurant => const Color(0xFFFFC8A0),
      Location.gasStation => const Color(0xFFFFFFFF),
      Location.countyFair =>
        afterHours ? const Color(0xFF8C93C8) : const Color(0xFFFFE2B0),
      _ => const Color(0xFFFFE6C8),
    };
    final strength = switch (location) {
      Location.fastFoodRestaurant => 0.32,
      Location.gasStation => 0.62,
      Location.countyFair => afterHours ? 0.22 : 0.4,
      _ => 0.4,
    };
    for (final c in _clouds) {
      final img = art('amb_cloud_${c.sprite + 1}');
      if (img == null) continue;
      final w = c.width * bg.width;
      final h = w * img.height / img.width;
      final p = _at(bg, c.x, c.y);
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromLTWH(p.dx, p.dy - h / 2, w, h),
        Paint()
          ..filterQuality = FilterQuality.low
          ..colorFilter = ColorFilter.mode(
            tint.withValues(alpha: c.alpha * strength),
            BlendMode.modulate,
          ),
      );
    }
  }

  /// The scenery layer, anchored to the painting (drawn under its dimming).
  void renderScene(Canvas canvas, Rect bg) {
    switch (location) {
      case Location.fastFoodRestaurant:
        _drawWindmill(canvas, bg);
        if (quality > 0) _drawVultures(canvas, bg);
      case Location.gasStation:
        _drawNeon(canvas, bg);
        if (_devil > 0 && quality > 0) _drawDustDevil(canvas, bg);
      case Location.countyFair:
        for (final b in quality > 0 ? _balloons : const <_Balloon>[]) {
          _drawBalloon(canvas, bg, b);
        }
      default:
        // The expansion's places animate through their own story props.
        break;
    }
    for (final c in _crossers) {
      _drawCrosser(canvas, bg, c);
    }
  }

  /// Lights that glow over the dimming (still soft: never a flash).
  void renderLights(Canvas canvas, Rect bg, {bool reducedFlashing = false}) {
    if (location != Location.countyFair) return;
    // The painted wheel: big and close at sunset, small and far after dark.
    final center = afterHours ? _at(bg, 0.919, 0.317) : _at(bg, 0.817, 0.212);
    final r = bg.width * (afterHours ? 0.079 : 0.237);
    final dot = afterHours ? 0.0055 : 0.009;
    if (afterHours && quality >= 2) {
      // The rides light the midway after dark: a steady, warm wash.
      LightPool.glow(
        canvas,
        _at(bg, 0.86, 0.37),
        bg.width * 0.3,
        const Color(0xFFFF9EC8),
        0.1,
        squash: 0.4,
      );
      LightPool.glow(
        canvas,
        _at(bg, 0.25, 0.37),
        bg.width * 0.34,
        const Color(0xFF8AD8FF),
        0.07,
        squash: 0.4,
      );
    }
    const n = 20;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n + _wheel;
      // A gentle chase round the rim (held steady with reduced flashing).
      final chase = reducedFlashing
          ? 0.7
          : 0.55 + 0.45 * math.sin(i * math.pi / 2.5 - _t * 2.2);
      final color = afterHours
          ? HSVColor.fromAHSV(
              1,
              (i * 360 / n + _t * 8) % 360,
              0.55,
              1,
            ).toColor()
          : const Color(0xFFFFE6A0);
      final p = center + Offset(math.cos(a) * r, math.sin(a) * r);
      final alpha = (afterHours ? 0.5 : 0.28) * chase;
      canvas.drawCircle(
        p,
        bg.width * dot,
        Paint()..color = color.withValues(alpha: alpha * 0.5),
      );
      canvas.drawCircle(
        p,
        bg.width * dot / 2,
        Paint()..color = color.withValues(alpha: alpha),
      );
    }
  }

  // ---- the pieces ----

  void _drawWindmill(Canvas canvas, Rect bg) {
    final base = _at(bg, 0.405, 0.704);
    final h = bg.height * 0.05;
    final ink = Paint()
      ..color = const Color(0xD9341A12)
      ..strokeWidth = math.max(1, bg.width * 0.0025)
      ..strokeCap = StrokeCap.round;
    final top = base - Offset(0, h);
    final spread = h * 0.18;
    canvas.drawLine(base + Offset(-spread, 0), top, ink);
    canvas.drawLine(base + Offset(spread, 0), top, ink);
    for (final f in [0.35, 0.65]) {
      final y = base.dy - h * f;
      final half = spread * (1 - f);
      canvas.drawLine(Offset(top.dx - half, y), Offset(top.dx + half, y), ink);
    }
    // Tail vane, then the fan, turning with the wind.
    canvas.drawLine(top, top + Offset(h * 0.32, -h * 0.02), ink);
    canvas.drawRect(
      Rect.fromLTWH(top.dx + h * 0.22, top.dy - h * 0.09, h * 0.14, h * 0.12),
      ink,
    );
    final r = h * 0.3;
    final blade = Paint()
      ..color = ink.color
      ..strokeWidth = math.max(1, bg.width * 0.0035);
    for (var i = 0; i < 10; i++) {
      final a = _windmill + i * math.pi / 5;
      canvas.drawLine(
        top + Offset(math.cos(a) * r * 0.25, math.sin(a) * r * 0.25),
        top + Offset(math.cos(a) * r, math.sin(a) * r),
        blade,
      );
    }
  }

  void _drawVultures(Canvas canvas, Rect bg) {
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xCC2A140E)
      ..strokeWidth = math.max(1.2, bg.width * 0.003)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (var i = 0; i < 2; i++) {
      final a = _t * 0.22 + i * math.pi * 0.9;
      final p = _at(
        bg,
        0.64 + math.cos(a) * 0.08 * (i == 0 ? 1 : 0.7),
        0.3 + math.sin(a) * 0.022 + i * 0.03,
      );
      final s = bg.width * 0.017;
      final flap = math.sin(_t * 2.6 + i) * 0.35;
      final path = Path()
        ..moveTo(p.dx - s, p.dy - s * (0.25 + flap))
        ..quadraticBezierTo(p.dx - s * 0.4, p.dy - s * 0.35, p.dx, p.dy)
        ..quadraticBezierTo(
          p.dx + s * 0.4,
          p.dy - s * 0.35,
          p.dx + s,
          p.dy - s * (0.25 + flap),
        );
      canvas.drawPath(path, ink);
    }
  }

  void _drawNeon(Canvas canvas, Rect bg) {
    // The "Desert Stop" sign breathes, slowly (no flicker).
    final p = _at(bg, 0.47, 0.335);
    final a = 0.07 + 0.05 * (0.5 + 0.5 * math.sin(_t * 1.3));
    canvas.drawCircle(
      p,
      bg.width * 0.11,
      Paint()
        ..shader = Gradient.radial(p, bg.width * 0.11, [
          Color.fromRGBO(255, 170, 90, a),
          const Color(0x00FFAA5A),
        ])
        ..blendMode = BlendMode.screen,
    );
  }

  void _drawDustDevil(Canvas canvas, Rect bg) {
    final life = (_devil / 9).clamp(0.0, 1.0);
    final fade = math.min(1.0, math.min(life * 4, (1 - life) * 4));
    final base = _at(bg, _devilX, 0.505);
    final h = bg.height * 0.05;
    for (var i = 0; i < 7; i++) {
      final f = i / 6;
      final wob = math.sin(_t * 5 + i * 1.3) * bg.width * 0.006 * (1 + f);
      canvas.drawOval(
        Rect.fromCenter(
          center: base + Offset(wob, -h * f),
          width: bg.width * (0.012 + 0.03 * f),
          height: h * 0.16,
        ),
        Paint()..color = Color.fromRGBO(214, 180, 130, 0.16 * fade),
      );
    }
  }

  void _drawBalloon(Canvas canvas, Rect bg, _Balloon b) {
    final p = _at(bg, b.x, b.y);
    final r = bg.width * 0.016;
    final string = Paint()
      ..color = const Color(0x99FFFFFF)
      ..strokeWidth = 1;
    canvas.drawLine(
      p + Offset(0, r),
      p + Offset(math.sin(b.t * 2) * r * 0.4, r * 3.2),
      string,
    );
    canvas.drawOval(
      Rect.fromCenter(center: p, width: r * 1.7, height: r * 2),
      Paint()..color = b.color.withValues(alpha: afterHours ? 0.8 : 0.92),
    );
    canvas.drawCircle(
      p + Offset(-r * 0.3, -r * 0.4),
      r * 0.25,
      Paint()..color = const Color(0x8CFFFFFF),
    );
  }

  void _drawCrosser(Canvas canvas, Rect bg, _Crosser c) {
    var x = c.x;
    var alpha = 1.0;
    // At the gas station the highway runs behind the station: traffic
    // slips behind the building instead of driving across its front.
    if (location == Location.gasStation && c.sight == null) {
      if (x > 0.3 && x < 0.72) return;
      alpha = math.min(1, math.min((0.3 - x).abs(), (x - 0.72).abs()) / 0.04);
    }
    final p = _at(bg, x, c.y);
    final u = bg.width;
    switch (c.kind) {
      case 'car':
        _car(canvas, p, u * 0.034, c.dir, alpha, const Color(0xFF4A2E22));
      case 'weed':
        _tumbleweed(canvas, p, u * 0.011, c.t, alpha);
      case 'sight':
        _sight(canvas, bg, p, c);
    }
  }

  void _car(Canvas canvas, Offset p, double len, int dir, double a, Color col) {
    // A little dust trail, then the car.
    for (var i = 1; i <= 4; i++) {
      canvas.drawCircle(
        p + Offset(-dir * len * (0.4 + i * 0.35), -len * 0.08),
        len * (0.12 + i * 0.05),
        Paint()..color = Color.fromRGBO(220, 190, 150, 0.22 * a / i),
      );
    }
    final body = Paint()..color = col.withValues(alpha: 0.9 * a);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: p, width: len, height: len * 0.26),
        Radius.circular(len * 0.08),
      ),
      body,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: p + Offset(-dir * len * 0.05, -len * 0.2),
          width: len * 0.5,
          height: len * 0.2,
        ),
        Radius.circular(len * 0.06),
      ),
      body,
    );
  }

  void _tumbleweed(Canvas canvas, Offset p, double r, double t, double a) {
    final hop = (math.sin(t * 5).abs()) * r * 0.9;
    final c = p - Offset(0, hop + r);
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..color = Color.fromRGBO(120, 88, 52, 0.85 * a)
      ..strokeWidth = math.max(0.8, r * 0.16);
    for (var i = 0; i < 5; i++) {
      final s = t * 4 + i * 1.25;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r * (0.55 + 0.1 * i % 3)),
        s,
        2.4,
        false,
        ink,
      );
    }
  }

  void _sight(Canvas canvas, Rect bg, Offset p, _Crosser c) {
    final u = bg.width;
    final dir = c.dir;
    final step = math.sin(c.t * 7);
    final dark = Paint()..color = const Color(0xE62A1A12);
    switch (c.sight!) {
      case Sight.bigfoot:
        // A tall, hairy silhouette strolling along the horizon, soda in hand.
        final h = u * 0.06;
        canvas.drawOval(
          Rect.fromCenter(
            center: p + Offset(0, -h * 0.62),
            width: h * 0.42,
            height: h * 0.6,
          ),
          dark,
        );
        canvas.drawCircle(
          p + Offset(dir * h * 0.05, -h * 0.98),
          h * 0.14,
          dark,
        );
        final leg = Paint()
          ..color = dark.color
          ..strokeWidth = h * 0.13
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          p + Offset(-h * 0.08, -h * 0.35),
          p + Offset(-h * 0.1 + step * h * 0.12, 0),
          leg,
        );
        canvas.drawLine(
          p + Offset(h * 0.08, -h * 0.35),
          p + Offset(h * 0.1 - step * h * 0.12, 0),
          leg,
        );
        canvas.drawLine(
          p + Offset(dir * h * 0.15, -h * 0.75),
          p + Offset(dir * h * 0.32, -h * 0.55),
          leg,
        );
        // The soda (with a straw).
        final cup = p + Offset(dir * h * 0.36, -h * 0.58);
        canvas.drawRect(
          Rect.fromCenter(center: cup, width: h * 0.12, height: h * 0.17),
          Paint()..color = const Color(0xFFE24A3A),
        );
        canvas.drawLine(
          cup + Offset(0, -h * 0.08),
          cup + Offset(dir * h * 0.04, -h * 0.17),
          Paint()
            ..color = const Color(0xFFFFFFFF)
            ..strokeWidth = 1,
        );
      case Sight.tumbleweedChase:
        // A tiny cowboy running for his life; the tumbleweed is winning.
        final h = u * 0.03;
        final cowboy = p + Offset(dir * h * 1.6, 0);
        final ink = Paint()
          ..color = dark.color
          ..strokeWidth = math.max(1.2, h * 0.12)
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          cowboy - Offset(0, h * 0.9),
          cowboy - Offset(0, h * 0.4),
          ink,
        );
        canvas.drawLine(
          cowboy - Offset(0, h * 0.4),
          cowboy + Offset(step * h * 0.3, 0),
          ink,
        );
        canvas.drawLine(
          cowboy - Offset(0, h * 0.4),
          cowboy + Offset(-step * h * 0.3, 0),
          ink,
        );
        canvas.drawLine(
          cowboy - Offset(0, h * 0.75),
          cowboy + Offset(dir * h * 0.3, -h * (1.1 + step * 0.1)),
          ink,
        );
        canvas.drawCircle(cowboy - Offset(0, h * 1.05), h * 0.16, ink);
        canvas.drawRect(
          Rect.fromCenter(
            center: cowboy - Offset(0, h * 1.22),
            width: h * 0.5,
            height: h * 0.08,
          ),
          ink,
        );
        _tumbleweed(canvas, p, h * 0.75, c.t * 1.4, 1);
      case Sight.pickleTruck:
        final len = u * 0.05;
        _car(canvas, p, len * 0.7, dir, 1, const Color(0xFF8C3A2A));
        final trailer = p + Offset(-dir * len * 0.95, 0);
        canvas.drawLine(
          p + Offset(-dir * len * 0.35, len * 0.06),
          trailer + Offset(dir * len * 0.3, len * 0.06),
          Paint()
            ..color = dark.color
            ..strokeWidth = 1.5,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: trailer - Offset(0, len * 0.12),
              width: len * 0.9,
              height: len * 0.3,
            ),
            Radius.circular(len * 0.15),
          ),
          Paint()..color = const Color(0xFF5E8F2E),
        );
        for (var i = 0; i < 4; i++) {
          canvas.drawCircle(
            trailer + Offset(-len * 0.3 + i * len * 0.2, -len * 0.18),
            len * 0.025,
            Paint()..color = const Color(0xFF3E6A1C),
          );
        }
      case Sight.lawnmower:
        final h = u * 0.028;
        final mower = Paint()..color = const Color(0xFF3C7A2E);
        canvas.drawRect(
          Rect.fromCenter(
            center: p - Offset(0, h * 0.25),
            width: h * 1.4,
            height: h * 0.5,
          ),
          mower,
        );
        canvas.drawCircle(p + Offset(-h * 0.45, 0), h * 0.18, dark);
        canvas.drawCircle(p + Offset(h * 0.45, 0), h * 0.22, dark);
        final ink = Paint()
          ..color = dark.color
          ..strokeWidth = math.max(1.2, h * 0.12)
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(p - Offset(0, h * 0.5), p - Offset(0, h * 1.1), ink);
        canvas.drawCircle(p - Offset(0, h * 1.3), h * 0.17, ink);
        canvas.drawRect(
          Rect.fromCenter(
            center: p - Offset(0, h * 1.47),
            width: h * 0.6,
            height: h * 0.09,
          ),
          ink,
        );
        // Grass clippings, flying out the back.
        for (var i = 0; i < 3; i++) {
          final f = (c.t * 2 + i / 3) % 1;
          canvas.drawCircle(
            p + Offset(-dir * h * (0.8 + f), -h * (0.2 + f * 0.5)),
            1.2,
            Paint()..color = Color.fromRGBO(110, 170, 70, 1 - f),
          );
        }
      case Sight.catBalloon:
        _hotAirBalloon(canvas, p, u * 0.05, cat: true);
      case Sight.cowBalloon:
        _hotAirBalloon(canvas, p, u * 0.045, cat: false);
    }
  }

  void _hotAirBalloon(Canvas canvas, Offset p, double r, {required bool cat}) {
    final bob = math.sin(_t * 0.8) * r * 0.08;
    final c = p + Offset(0, bob);
    final skin = cat ? const Color(0xFF9A8C7E) : const Color(0xFFF4F0E8);
    final ink = Paint()..color = const Color(0xFF3A2A20);
    if (cat) {
      // Ears.
      for (final s in [-1.0, 1.0]) {
        canvas.drawPath(
          Path()
            ..moveTo(c.dx + s * r * 0.75, c.dy - r * 0.45)
            ..lineTo(c.dx + s * r * 0.55, c.dy - r * 1.15)
            ..lineTo(c.dx + s * r * 0.15, c.dy - r * 0.8)
            ..close(),
          Paint()..color = skin,
        );
      }
    } else {
      // Antenna, of course.
      canvas.drawLine(
        c - Offset(0, r * 0.9),
        c - Offset(-r * 0.2, r * 1.4),
        Paint()
          ..color = const Color(0xFF3A2A20)
          ..strokeWidth = 1.4,
      );
      canvas.drawCircle(
        c - Offset(-r * 0.2, r * 1.45),
        r * 0.1,
        Paint()..color = const Color(0xFF9CFF6A),
      );
    }
    canvas.drawCircle(c, r, Paint()..color = skin);
    if (!cat) {
      // Cow spots.
      for (final o in const [
        Offset(-0.4, -0.3),
        Offset(0.35, 0.25),
        Offset(0.1, -0.55),
      ]) {
        canvas.drawCircle(c + o * r, r * 0.22, ink);
      }
    }
    // Eyes, half closed (it is a balloon of somebody unimpressed).
    for (final s in [-1.0, 1.0]) {
      final e = c + Offset(s * r * 0.35, -r * 0.05);
      canvas.drawOval(
        Rect.fromCenter(center: e, width: r * 0.26, height: r * 0.12),
        Paint()
          ..color = cat ? const Color(0xFF9CC46A) : const Color(0xFF2A1A10),
      );
      canvas.drawLine(
        e - Offset(r * 0.15, r * 0.03),
        e + Offset(r * 0.15, -r * 0.03),
        Paint()
          ..color = const Color(0xFF3A2A20)
          ..strokeWidth = 1.5,
      );
    }
    if (cat) {
      canvas.drawLine(
        c + Offset(-r * 0.12, r * 0.35),
        c + Offset(r * 0.12, r * 0.35),
        Paint()
          ..color = const Color(0xFF3A2A20)
          ..strokeWidth = 1.5,
      );
    }
    // Ropes and the basket.
    final basket = c + Offset(0, r * 1.7);
    final rope = Paint()
      ..color = const Color(0xB33A2A20)
      ..strokeWidth = 1;
    canvas.drawLine(
      c + Offset(-r * 0.6, r * 0.75),
      basket + Offset(-r * 0.2, 0),
      rope,
    );
    canvas.drawLine(
      c + Offset(r * 0.6, r * 0.75),
      basket + Offset(r * 0.2, 0),
      rope,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: basket + Offset(0, r * 0.12),
        width: r * 0.5,
        height: r * 0.3,
      ),
      Paint()..color = const Color(0xFF8A5A2E),
    );
  }
}

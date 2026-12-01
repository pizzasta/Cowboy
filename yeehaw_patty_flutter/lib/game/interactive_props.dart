import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Where the standoff is happening. The Drive-Thru backdrop stays; each
/// location dresses the roadside with its own props. Drop in
/// `bg_gas_station.jpg` / `bg_county_fair.jpg` to give a location its own
/// backdrop too.
enum Location {
  fastFoodRestaurant('THE DRIVE-THRU', null),
  gasStation('THE GAS STATION', 'bg_gas_station'),
  countyFair('THE COUNTY FAIR', 'bg_county_fair');

  const Location(this.title, this.backdrop);
  final String title;
  final String? backdrop;

  /// Waves 1-3 Drive-Thru, 4-6 Gas Station, 7-9 County Fair, 10 back at the
  /// Drive-Thru for the finale; Night Shift cycles every 3 waves.
  static Location forWave(int wave) {
    if (wave <= 3) return fastFoodRestaurant;
    if (wave <= 6) return gasStation;
    if (wave <= 9) return countyFair;
    if (wave == 10) return fastFoodRestaurant;
    return values[((wave - 11) ~/ 3) % values.length];
  }
}

enum PropKind {
  cactus(3, 2, 'Ow.'),
  window(1, 2, '*SHATTER*'),
  sign(4, 3, 'TIMBER!'),
  tumbleweed(1, 2, '*rolls away*'),
  barrel(1, 1, 'KA-SPLOOSH!'),
  vehicle(5, 5, '*HONK*');

  const PropKind(this.hp, this.coins, this.shout);

  /// Hits to break it.
  final int hp;

  /// Greasy Gold hidden inside.
  final int coins;
  final String shout;

  /// Barrels and vehicles blow up and set off what's around them.
  bool get explodes => this == barrel || this == vehicle;
}

/// Hidden collectibles, one set per location. Found once, kept forever.
enum Collectible {
  luckySpur('Lucky Spur', Location.fastFoodRestaurant),
  goldenSpork('Golden Spork', Location.fastFoodRestaurant),
  gasCoupon('1987 Gas Coupon', Location.gasStation),
  fuzzyDice('Fuzzy Dice', Location.gasStation),
  blueRibbon('Blue Ribbon (Pickle Category)', Location.countyFair),
  cornDogStick('Commemorative Corn Dog Stick', Location.countyFair);

  const Collectible(this.title, this.location);
  final String title;
  final Location location;

  String get saveId => 'collectible.$name';
}

class PropSpec {
  const PropSpec(
    this.kind,
    this.fx,
    this.depth,
    this.width, {
    this.label,
    this.backdropRect,
  });

  final PropKind kind;

  /// Horizontal position (0-1 of the screen) of the prop's base.
  final double fx;

  /// 0 = on the horizon, 1 = at Patty's feet.
  final double depth;

  /// Width as a fraction of the screen at depth 1.
  final double width;

  /// Text on signs.
  final String? label;

  /// For props that are part of the backdrop art (the Drive-Thru's own
  /// window and sign): their rect as fractions of the backdrop.
  final Rect? backdropRect;
}

class Prop {
  Prop(this.spec) : hp = spec.kind.hp;
  final PropSpec spec;
  int hp;
  Rect rect = Rect.zero;
  double shake = 0; // wobble after a hit
  double swing = 0; // signs swing on their posts
  double fall = 0; // 0..1 as broken things topple / roll away
  final List<Offset> holes = []; // bullet holes, relative to rect (0-1)

  PropKind get kind => spec.kind;
  bool get broken => hp <= 0;
  bool get gone =>
      broken && (kind == PropKind.tumbleweed || kind.explodes) && fall >= 1;
}

/// What happened when a prop was hit. The game turns these into gold,
/// particles, sounds, chain reactions and collectibles.
class PropHit {
  PropHit(this.prop, {required this.broke});
  final Prop prop;
  final bool broke;
}

/// The interactive roadside for the current [location].
class PropField {
  PropField({math.Random? rng}) : _rng = rng ?? math.Random();
  final math.Random _rng;
  Location location = Location.fastFoodRestaurant;
  final List<Prop> props = [];

  static const Map<Location, List<PropSpec>> layouts = {
    Location.fastFoodRestaurant: [
      // Part of the backdrop art
      PropSpec(
        PropKind.window,
        0.74,
        0.5,
        0.1,
        backdropRect: Rect.fromLTRB(0.705, 0.696, 0.776, 0.767),
      ),
      PropSpec(
        PropKind.sign,
        0.83,
        0.4,
        0.3,
        backdropRect: Rect.fromLTRB(0.68, 0.577, 0.987, 0.636),
      ),
      PropSpec(PropKind.cactus, 0.1, 0.3, 0.13),
      PropSpec(PropKind.tumbleweed, 0.3, 0.42, 0.11),
      PropSpec(PropKind.barrel, 0.64, 0.56, 0.1),
    ],
    Location.gasStation: [
      PropSpec(PropKind.sign, 0.22, 0.2, 0.24, label: 'GAS 99¢'),
      PropSpec(PropKind.vehicle, 0.8, 0.5, 0.36),
      PropSpec(PropKind.barrel, 0.58, 0.55, 0.1),
      PropSpec(PropKind.barrel, 0.64, 0.48, 0.1),
      PropSpec(PropKind.cactus, 0.06, 0.6, 0.12),
      PropSpec(PropKind.window, 0.38, 0.26, 0.14, label: 'PAY HERE'),
    ],
    Location.countyFair: [
      PropSpec(PropKind.sign, 0.5, 0.1, 0.36, label: 'COUNTY FAIR'),
      PropSpec(PropKind.window, 0.82, 0.42, 0.18, label: 'TICKETS'),
      PropSpec(PropKind.barrel, 0.22, 0.5, 0.1),
      PropSpec(PropKind.barrel, 0.66, 0.56, 0.1),
      PropSpec(PropKind.tumbleweed, 0.4, 0.38, 0.1),
      PropSpec(PropKind.cactus, 0.07, 0.3, 0.12),
    ],
  };

  /// OSHA Nightmare stacks a few extra barrels by the road.
  static const oshaExtras = [
    PropSpec(PropKind.barrel, 0.2, 0.66, 0.1),
    PropSpec(PropKind.barrel, 0.7, 0.36, 0.1),
  ];

  /// [hasArt] says whether a prop's image exists. Props without art are
  /// left out entirely (no code-drawn stand-ins) until their PNG is added.
  void setLocation(
    Location l, {
    bool osha = false,
    bool Function(String asset)? hasArt,
  }) {
    location = l;
    bool keep(PropSpec s) =>
        hasArt == null || s.backdropRect != null || hasArt(assetFor(s.kind));
    props
      ..clear()
      ..addAll(layouts[l]!.where(keep).map(Prop.new))
      ..addAll(osha ? oshaExtras.where(keep).map(Prop.new) : const <Prop>[]);
  }

  /// Positions every prop for the current screen.
  void layout({
    required Size screen,
    required double horizonY,
    required double groundY,
    required Rect backdrop,
    required double Function(String asset) aspect, // height / width
  }) {
    for (final p in props) {
      final s = p.spec;
      if (s.backdropRect != null) {
        final b = s.backdropRect!;
        p.rect = Rect.fromLTRB(
          backdrop.left + backdrop.width * b.left,
          backdrop.top + backdrop.height * b.top,
          backdrop.left + backdrop.width * b.right,
          backdrop.top + backdrop.height * b.bottom,
        );
        continue;
      }
      final scale = 0.8 + 0.6 * s.depth; // nearer props are bigger
      final w = screen.width * s.width * scale;
      final h = w * aspect(assetFor(s.kind));
      final baseY = horizonY + (groundY - horizonY) * s.depth;
      p.rect = Rect.fromLTWH(screen.width * s.fx - w / 2, baseY - h, w, h);
    }
  }

  static String assetFor(PropKind k) => switch (k) {
    PropKind.cactus => 'prop_cactus',
    PropKind.barrel => 'prop_barrel',
    PropKind.tumbleweed => 'hazard_tumbleweed',
    PropKind.vehicle => 'prop_vehicle',
    PropKind.sign => 'prop_sign',
    PropKind.window => 'prop_booth',
  };

  /// The prop under [p], frontmost first. Only called for shots that missed
  /// every target, so props never block a real hit.
  Prop? hitTest(Offset p) {
    Prop? best;
    for (final prop in props) {
      if (prop.broken) continue;
      if (prop.rect.inflate(4).contains(p)) {
        if (best == null || prop.rect.bottom > best.rect.bottom) best = prop;
      }
    }
    return best;
  }

  PropHit hit(Prop prop, Offset at) {
    prop.hp -= 1;
    prop.shake = 1;
    if (prop.kind == PropKind.sign) prop.swing = 1;
    if (prop.rect.width > 0 && prop.holes.length < 8) {
      prop.holes.add(
        Offset(
          ((at.dx - prop.rect.left) / prop.rect.width).clamp(0.0, 1.0),
          ((at.dy - prop.rect.top) / prop.rect.height).clamp(0.0, 1.0),
        ),
      );
    }
    return PropHit(prop, broke: prop.broken);
  }

  /// Unbroken props within [radius] of [center] (for chain reactions).
  List<Prop> near(Offset center, double radius) => [
    for (final p in props)
      if (!p.broken && (p.rect.center - center).distance <= radius) p,
  ];

  /// Rolls for a hidden collectible in a broken prop. Bigger props hide more.
  Collectible? rollCollectible(Prop prop, Set<String> found) {
    final chance = switch (prop.kind) {
      PropKind.vehicle => 0.35,
      PropKind.window || PropKind.sign => 0.2,
      _ => 0.1,
    };
    if (_rng.nextDouble() > chance) return null;
    final left = Collectible.values
        .where((c) => c.location == location && !found.contains(c.saveId))
        .toList();
    if (left.isEmpty) return null;
    return left[_rng.nextInt(left.length)];
  }

  void update(double dt) {
    for (final p in props) {
      p.shake = math.max(0, p.shake - dt * 4);
      p.swing = math.max(0, p.swing - dt * 0.8);
      if (p.broken && p.fall < 1) {
        p.fall = math.min(1, p.fall + dt * (p.kind.explodes ? 3 : 1.6));
      }
    }
  }

  // ------------------------------------------------------------------
  // Drawing
  // ------------------------------------------------------------------

  void render(
    Canvas canvas, {
    required double time,
    required ui.Image? Function(String asset) image,
    required ui.Image tumbleweed,
  }) {
    final sorted = props.toList()
      ..sort((a, b) => a.rect.bottom.compareTo(b.rect.bottom));
    for (final p in sorted) {
      if (p.gone) continue;
      final r = p.rect;
      canvas.save();
      final wobble = math.sin(time * 40) * 3 * p.shake;
      canvas.translate(r.center.dx + wobble, r.bottom);
      final alpha = p.kind.explodes && p.broken ? (1 - p.fall) : 1.0;
      if (p.spec.backdropRect != null) {
        _drawBackdropDamage(canvas, p, r);
        canvas.restore();
        continue;
      }
      switch (p.kind) {
        case PropKind.sign:
          final topple = p.broken ? p.fall * 1.3 : 0.0;
          canvas.rotate(math.sin(time * 6) * 0.12 * p.swing + topple);
        case PropKind.cactus:
          if (p.broken) canvas.rotate(0.5 * p.fall); // droops, defeated
        case PropKind.tumbleweed:
          if (p.broken) {
            canvas.translate(p.fall * 400, -math.sin(p.fall * math.pi) * 40);
            canvas.rotate(p.fall * 12);
          }
        default:
          break;
      }
      final dst = Rect.fromLTWH(-r.width / 2, -r.height, r.width, r.height);
      final paint = Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, alpha);
      final custom = image(assetFor(p.kind));
      if (p.kind == PropKind.tumbleweed) {
        _image(canvas, tumbleweed, dst, paint);
      } else if (custom != null) {
        _image(canvas, custom, dst, paint);
        // One blank sign / booth image serves every location: write the label.
        final label = p.spec.label;
        if (label != null) {
          final tp = _label(label, 18, const Color(0xFFF0DBAD));
          final area = p.kind == PropKind.sign
              ? Rect.fromLTWH(dst.left, dst.top, dst.width, dst.height * 0.42)
              : Rect.fromLTWH(
                  dst.left,
                  dst.bottom - dst.height * 0.32,
                  dst.width,
                  dst.height * 0.2,
                );
          final s = math.min(1.0, area.width * 0.8 / tp.width);
          canvas.save();
          canvas.translate(area.center.dx, area.center.dy);
          canvas.scale(s);
          tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
          canvas.restore();
        }
      } else {
        _drawPlaceholder(canvas, p, dst, alpha, time);
      }
      for (final h in p.holes) {
        final c = Offset(
          dst.left + dst.width * h.dx,
          dst.top + dst.height * h.dy,
        );
        canvas.drawCircle(
          c,
          2.6,
          Paint()..color = Color.fromRGBO(30, 16, 8, alpha * 0.9),
        );
      }
      canvas.restore();
    }
  }

  void _image(Canvas canvas, ui.Image img, Rect dst, Paint paint) {
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      dst,
      paint,
    );
  }

  /// The Drive-Thru's own window and sign live in the backdrop: draw the
  /// damage on top (cracks, bullet holes, a dangling plank).
  void _drawBackdropDamage(Canvas canvas, Prop p, Rect r) {
    canvas.translate(-r.center.dx, -r.bottom); // back to screen space
    for (final h in p.holes) {
      final c = Offset(r.left + r.width * h.dx, r.top + r.height * h.dy);
      canvas.drawCircle(c, 3, Paint()..color = const Color(0xE61E1008));
    }
    if (p.kind == PropKind.window && p.broken) {
      final crack = Paint()
        ..color = const Color(0xCCFFFFFF)
        ..strokeWidth = 1.2
        ..style = PaintingStyle.stroke;
      final c = r.center;
      for (var i = 0; i < 9; i++) {
        final a = i / 9 * math.pi * 2 + 0.3;
        canvas.drawLine(
          c,
          c + Offset(math.cos(a), math.sin(a)) * r.width * 0.7,
          crack,
        );
      }
      canvas.drawRect(r, Paint()..color = const Color(0x55101820));
    }
    if (p.kind == PropKind.sign && p.broken) {
      // One end gives way: a dark gap where the plank used to sit.
      canvas.drawRect(
        Rect.fromLTWH(r.left, r.top, r.width * 0.35 * p.fall, r.height),
        Paint()..color = const Color(0x66000000),
      );
    }
  }

  static final Map<String, TextPainter> _labels = {};

  TextPainter _label(String text, double size, Color color) =>
      _labels.putIfAbsent('$text@$size', () {
        return TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(fontFamily: 'Rye', fontSize: size, color: color),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
      });

  /// Simple painted stand-ins for props there's no art for yet.
  void _drawPlaceholder(
    Canvas canvas,
    Prop p,
    Rect d,
    double alpha,
    double time,
  ) {
    Color c(int argb) => Color(argb).withValues(alpha: alpha);
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = c(0xFF2A1608);
    switch (p.kind) {
      case PropKind.cactus:
        final g = Paint()..color = c(0xFF4E7A35);
        final trunk = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            d.center.dx - d.width * 0.14,
            d.top,
            d.width * 0.28,
            d.height,
          ),
          Radius.circular(d.width * 0.14),
        );
        canvas.drawRRect(trunk, g);
        canvas.drawRRect(trunk, outline);
        for (final side in [-1.0, 1.0]) {
          final arm = RRect.fromRectAndRadius(
            Rect.fromLTWH(
              d.center.dx + side * d.width * 0.32 - d.width * 0.1,
              d.top + d.height * (side < 0 ? 0.25 : 0.35),
              d.width * 0.2,
              d.height * 0.35,
            ),
            Radius.circular(d.width * 0.1),
          );
          canvas.drawRRect(arm, g);
          canvas.drawRRect(arm, outline);
        }
      case PropKind.barrel:
        final body = RRect.fromRectAndRadius(
          d,
          Radius.circular(d.width * 0.18),
        );
        canvas.drawRRect(body, Paint()..color = c(0xFF8A5A2E));
        for (final f in [0.2, 0.8]) {
          canvas.drawRect(
            Rect.fromLTWH(d.left, d.top + d.height * f - 3, d.width, 6),
            Paint()..color = c(0xFF4A4A4A),
          );
        }
        // Ketchup drip label
        canvas.drawCircle(
          d.center,
          d.width * 0.18,
          Paint()..color = c(0xFFB3160F),
        );
        canvas.drawRRect(body, outline);
      case PropKind.vehicle:
        // An abandoned, sun-bleached pickup.
        final body = Paint()..color = c(0xFF9A5B3A);
        final cab = Rect.fromLTWH(
          d.left + d.width * 0.12,
          d.top,
          d.width * 0.38,
          d.height * 0.5,
        );
        final bed = Rect.fromLTWH(
          d.left,
          d.top + d.height * 0.4,
          d.width,
          d.height * 0.38,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(cab, const Radius.circular(8)),
          body,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bed, const Radius.circular(6)),
          body,
        );
        canvas.drawRect(
          cab.deflate(cab.width * 0.15).translate(0, -cab.height * 0.05),
          Paint()..color = c(0xFF5D7684),
        );
        for (final f in [0.2, 0.8]) {
          final wheel = Offset(
            d.left + d.width * f,
            d.bottom - d.height * 0.14,
          );
          canvas.drawCircle(
            wheel,
            d.height * 0.16,
            Paint()..color = c(0xFF1E1E1E),
          );
          canvas.drawCircle(
            wheel,
            d.height * 0.07,
            Paint()..color = c(0xFFB8B8B8),
          );
        }
        canvas.drawRRect(
          RRect.fromRectAndRadius(bed, const Radius.circular(6)),
          outline,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(cab, const Radius.circular(8)),
          outline,
        );
        // Rust spots
        for (var i = 0; i < 5; i++) {
          canvas.drawCircle(
            Offset(d.left + d.width * (0.1 + i * 0.18), d.top + d.height * 0.6),
            3,
            Paint()..color = c(0xFF5A2A14),
          );
        }
      case PropKind.sign:
        final post = Paint()..color = c(0xFF5A3518);
        canvas.drawRect(
          Rect.fromLTWH(
            d.center.dx - 4,
            d.top + d.height * 0.3,
            8,
            d.height * 0.7,
          ),
          post,
        );
        final board = Rect.fromLTWH(d.left, d.top, d.width, d.height * 0.42);
        canvas.drawRRect(
          RRect.fromRectAndRadius(board, const Radius.circular(4)),
          Paint()..color = c(0xFF8E5A2E),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(board, const Radius.circular(4)),
          outline,
        );
        final text = p.spec.label ?? 'EAT HERE';
        final tp = _label(text, 18, const Color(0xFFF0DBAD));
        final s = math.min(1.0, board.width * 0.86 / tp.width);
        canvas.save();
        canvas.translate(board.center.dx, board.center.dy);
        canvas.scale(s);
        tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
        canvas.restore();
      case PropKind.window:
        // A little kiosk / ticket booth with a service window.
        final booth = Paint()..color = c(0xFFB0472E);
        canvas.drawRect(d, booth);
        final roof = Path()
          ..moveTo(d.left - 6, d.top + 4)
          ..lineTo(d.center.dx, d.top - d.height * 0.18)
          ..lineTo(d.right + 6, d.top + 4)
          ..close();
        canvas.drawPath(roof, Paint()..color = c(0xFFF0DBAD));
        final glass = Rect.fromLTWH(
          d.left + d.width * 0.18,
          d.top + d.height * 0.22,
          d.width * 0.64,
          d.height * 0.36,
        );
        canvas.drawRect(
          glass,
          Paint()..color = c(p.broken ? 0xFF1E2830 : 0xFF9EC4D8),
        );
        if (p.broken) {
          final crack = Paint()
            ..color = c(0xCCFFFFFF)
            ..strokeWidth = 1.2;
          for (var i = 0; i < 8; i++) {
            final a = i / 8 * math.pi * 2;
            canvas.drawLine(
              glass.center,
              glass.center +
                  Offset(math.cos(a), math.sin(a)) * glass.width * 0.6,
              crack,
            );
          }
        }
        canvas.drawRect(d, outline);
        if (p.spec.label != null) {
          final tp = _label(p.spec.label!, 11, const Color(0xFFFFF4DC));
          tp.paint(
            canvas,
            Offset(d.center.dx - tp.width / 2, d.bottom - d.height * 0.3),
          );
        }
      case PropKind.tumbleweed:
        break;
    }
  }
}

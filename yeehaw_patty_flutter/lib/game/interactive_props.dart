import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'motion.dart';

/// Where the standoff is happening. Each location has its own backdrop and
/// its own road: [horizon] and [vanishX] are where the road disappears, as
/// fractions of the backdrop image, so burgers always charge down the road
/// that's actually painted there.
enum Location {
  fastFoodRestaurant('THE DRIVE-THRU', 'bg_desert_sunset', 0.693, 0.266),
  gasStation('THE ABANDONED GAS STATION', 'bg_gas_station', 0.475, 0.18),
  countyFair('THE COUNTY FAIR', 'bg_county_fair', 0.41, 0.51),
  // The extended story (Chapters 5-9, Waves 11-25).
  motel('THE ROADSIDE MOTEL', 'bg_motel', 0.44, 0.5),
  grocery('THE GROCERY STORE', 'bg_grocery', 0.47, 0.5),
  area57('AREA 57', 'bg_area57', 0.42, 0.5),
  factory('THE BURGER FACTORY', 'bg_factory', 0.47, 0.5),
  corporate('CORPORATE HEADQUARTERS', 'bg_corporate', 0.52, 0.5),
  // The secret final chapter (Waves 26-30).
  mothership('AREA 58: THE MOTHERSHIP', 'bg_mothership', 0.46, 0.5);

  const Location(this.title, this.backdrop, this.horizon, this.vanishX);
  final String title;
  final String backdrop;
  final double horizon;
  final double vanishX;

  /// The three places of the original campaign (and of Night Shift).
  static const classic = [fastFoodRestaurant, gasStation, countyFair];

  /// A place from the extended story.
  bool get isExpansion => !classic.contains(this);

  /// Waves 1-3 the desert Drive-Thru, 4-6 the Gas Station, 7-9 the County
  /// Fair, 10 back at the Drive-Thru for the showdown. The story then moves
  /// on three waves per place: 11-13 the Motel, 14-16 the Grocery Store,
  /// 17-19 Area 57, 20-22 the Burger Factory, 23-25 Corporate, and then
  /// (secretly) 26-30 the Mothership. Night Shift
  /// (its own mode) cycles the original three every 3 waves.
  static Location forWave(int wave, {bool night = false}) {
    if (wave <= 3) return fastFoodRestaurant;
    if (wave <= 6) return gasStation;
    if (wave <= 9) return countyFair;
    if (wave == 10) return fastFoodRestaurant;
    if (night) return classic[((wave - 11) ~/ 3) % classic.length];
    if (wave > 25) return mothership; // the secret final chapter: 26-30
    return const [motel, grocery, area57, factory, corporate][((wave - 11) ~/ 3)
        .clamp(0, 4)];
  }
}

enum PropKind {
  cactus(3, 1, 'Ow.'),
  window(2, 2, '*SHATTER*'), // the ticket booth / service kiosk
  sign(1, 1, 'TIMBER!'),
  tumbleweed(1, 1, '*rolls away*'),
  barrel(2, 1, 'KA-SPLOOSH!'),
  vehicle(3, 3, '*CLUNK*');

  const PropKind(this.hp, this.coins, this.shout);

  /// Hits to break it.
  final int hp;

  /// Greasy Gold hidden inside (kept smaller than combat rewards).
  final int coins;
  final String shout;

  /// Only ketchup barrels blow up (and set off other barrels).
  bool get explodes => this == barrel;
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

/// A candidate spot for a prop. Each visit picks a random subset of these
/// (by [chance]) and nudges them a little, so no two runs look the same.
class PropSpec {
  const PropSpec(
    this.kind,
    this.fx,
    this.depth,
    this.width, {
    this.chance = 1,
    this.backdropRect,
  });

  final PropKind kind;

  /// Horizontal position (0-1 of the screen) of the prop's base.
  final double fx;

  /// 0 = on the horizon, 1 = at Patty's feet.
  final double depth;

  /// Width as a fraction of the screen at depth 1.
  final double width;

  /// Chance this spot is used on a given visit.
  final double chance;

  /// For props that are part of the backdrop art (the Drive-Thru's own
  /// window and sign): their rect as fractions of the backdrop.
  final Rect? backdropRect;
}

class Prop {
  Prop(this.spec, {double? fx, double? depth, this.label})
    : hp = spec.kind.hp,
      fx = fx ?? spec.fx,
      depth = depth ?? spec.depth;
  final PropSpec spec;
  final double fx, depth;

  /// A paper notice nailed onto signs (location-specific message).
  final String? label;
  int hp;
  Rect rect = Rect.zero;
  double shake = 0; // wobble after a hit

  /// Leans away from the shot and rocks back on its base (radians).
  final Spring lean = Spring(stiffness: 210, damping: 7);

  /// Personal phase so props don't sway in sync in the wind.
  final double windPhase = math.Random().nextDouble() * 6.28;
  double flash = 0; // white impact flash
  double swing = 0; // signs swing on their posts
  double fall = 0; // 0..1 as broken things topple / collapse / burst
  final List<Offset> holes = []; // bullet holes, relative to rect (0-1)

  PropKind get kind => spec.kind;
  bool get broken => hp <= 0;
  double get damage => 1 - hp / kind.hp; // 0 = pristine, 1 = destroyed

  /// Gone from the scene (barrels after the blast, tumbleweeds rolled off).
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

  /// Candidate spots per location. Desert: cacti, tumbleweeds, weathered
  /// signs. Gas station: the abandoned pickup, barrels, gas signs. Fair:
  /// ticket booths, fair signs, barrels.
  static const Map<Location, List<PropSpec>> layouts = {
    Location.fastFoodRestaurant: [
      // Part of the Drive-Thru backdrop art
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
      PropSpec(PropKind.cactus, 0.9, 0.3, 0.1, chance: 0.5),
      PropSpec(PropKind.tumbleweed, 0.3, 0.42, 0.11, chance: 0.8),
      PropSpec(PropKind.sign, 0.08, 0.62, 0.17, chance: 0.6),
      PropSpec(PropKind.barrel, 0.64, 0.56, 0.1, chance: 0.6),
    ],
    Location.gasStation: [
      // Decoration hugs the edges; the middle is for burgers.
      PropSpec(PropKind.vehicle, 0.82, 0.45, 0.42),
      // The barrel pair stays close enough to set each other off.
      PropSpec(PropKind.barrel, 0.9, 0.66, 0.1),
      PropSpec(PropKind.barrel, 0.8, 0.6, 0.1, chance: 0.7),
      PropSpec(PropKind.sign, 0.09, 0.72, 0.18),
      PropSpec(PropKind.cactus, 0.92, 0.75, 0.11, chance: 0.5),
      PropSpec(PropKind.tumbleweed, 0.4, 0.35, 0.09, chance: 0.6),
    ],
    Location.countyFair: [
      PropSpec(PropKind.window, 0.12, 0.62, 0.2),
      PropSpec(PropKind.window, 0.9, 0.55, 0.18, chance: 0.6),
      PropSpec(PropKind.sign, 0.82, 0.78, 0.18),
      PropSpec(PropKind.barrel, 0.06, 0.42, 0.09),
      PropSpec(PropKind.barrel, 0.94, 0.4, 0.09, chance: 0.7),
      PropSpec(PropKind.barrel, 0.2, 0.78, 0.1, chance: 0.5),
    ],
    // The extended story keeps its props to the edges too: the painted
    // scenery already fills each place, so only a few breakables join it.
    Location.motel: [
      PropSpec(PropKind.sign, 0.9, 0.62, 0.16),
      PropSpec(PropKind.barrel, 0.08, 0.72, 0.09, chance: 0.7),
      PropSpec(PropKind.cactus, 0.93, 0.36, 0.09, chance: 0.6),
    ],
    Location.grocery: [
      PropSpec(PropKind.sign, 0.1, 0.7, 0.16),
      PropSpec(PropKind.barrel, 0.92, 0.74, 0.09, chance: 0.7),
    ],
    Location.area57: [
      PropSpec(PropKind.sign, 0.9, 0.68, 0.16),
      PropSpec(PropKind.barrel, 0.06, 0.6, 0.09),
      PropSpec(PropKind.barrel, 0.14, 0.66, 0.09, chance: 0.7),
      PropSpec(PropKind.tumbleweed, 0.35, 0.36, 0.08, chance: 0.5),
    ],
    Location.factory: [
      PropSpec(PropKind.barrel, 0.9, 0.82, 0.1),
      PropSpec(PropKind.barrel, 0.82, 0.86, 0.1, chance: 0.7),
      PropSpec(PropKind.sign, 0.1, 0.82, 0.16, chance: 0.7),
    ],
    Location.corporate: [
      PropSpec(PropKind.sign, 0.1, 0.72, 0.16),
      PropSpec(PropKind.window, 0.9, 0.62, 0.16, chance: 0.6),
    ],
    Location.mothership: [
      PropSpec(PropKind.barrel, 0.9, 0.84, 0.1, chance: 0.7),
      PropSpec(PropKind.sign, 0.1, 0.8, 0.16, chance: 0.7),
    ],
  };

  /// OSHA Nightmare stacks a few extra barrels by the road.
  static const oshaExtras = [
    PropSpec(PropKind.barrel, 0.2, 0.66, 0.1),
    PropSpec(PropKind.barrel, 0.76, 0.36, 0.1),
  ];

  /// Location-specific messages for the paper notices nailed on signs.
  /// null shows the sign's own painting ("HAW LILL").
  static const Map<Location, List<String?>> signMessages = {
    Location.fastFoodRestaurant: [
      null,
      'NO REFUNDS',
      'DRIVE-THRU →',
      'BEWARE OF BURGERS',
    ],
    Location.gasStation: [
      'GAS 99¢',
      'NO REFUNDS',
      'LAST GAS 400 MI',
      'CASH ONLY',
    ],
    Location.countyFair: [
      'COUNTY FAIR',
      'NO REFUNDS',
      'PIE CONTEST →',
      'FRIED EVERYTHING',
    ],
    Location.motel: [
      'VACANCY (ALIENS)',
      'NO LIFEGUARD',
      'ICE MACHINE: ???',
      'POOL CLOSED*',
    ],
    Location.grocery: [
      'CLEANUP AISLE 5',
      'NO REFUNDS',
      'PICKLES ON SALE',
      'ALL ORGANIC*',
    ],
    Location.area57: [
      'NOTHING TO SEE',
      'AUTHORIZED ONLY',
      'NO PHOTOS',
      'TOP SECRET',
    ],
    Location.factory: [
      'HAIRNETS REQUIRED',
      'DAYS SAFE: 0',
      'TASTE NOTHING',
      'NO PICKLE QUESTIONS',
    ],
    Location.corporate: [
      'SYNERGY',
      'NO REFUNDS',
      'BOARDROOM →',
      'WE ARE FAMILY*',
    ],
    Location.mothership: [
      'DO NOT TAP THE GLASS',
      'GRAVITY: OPTIONAL',
      'CONTAINMENT →',
      'NO PICKLES PAST HERE',
    ],
  };

  /// Picks this visit's props. [hasArt] says whether a prop's image exists;
  /// props without art are left out entirely (no code-drawn stand-ins).
  void setLocation(
    Location l, {
    bool osha = false,
    bool Function(String asset)? hasArt,
  }) {
    location = l;
    props.clear();
    final messages = signMessages[l]!;
    final specs = [...layouts[l]!, if (osha) ...oshaExtras];
    for (final s in specs) {
      if (hasArt != null &&
          s.backdropRect == null &&
          !hasArt(assetFor(s.kind))) {
        continue;
      }
      if (s.backdropRect != null) {
        props.add(Prop(s));
        continue;
      }
      if (_rng.nextDouble() > s.chance) continue;
      var fx = s.fx + (_rng.nextDouble() - 0.5) * 0.08;
      final depth = (s.depth + (_rng.nextDouble() - 0.5) * 0.08).clamp(
        0.2,
        0.8,
      );
      fx = _clearOfRoad(l, fx, depth, s.width);
      props.add(
        Prop(
          s,
          fx: fx,
          depth: depth,
          label: s.kind == PropKind.sign
              ? messages[_rng.nextInt(messages.length)]
              : null,
        ),
      );
    }
  }

  /// Keeps props off the road burgers charge down (and off Patty).
  static double _clearOfRoad(Location l, double fx, double depth, double w) {
    final roadX = l.vanishX + (0.5 - l.vanishX) * depth;
    final roadHalf = 0.05 + 0.2 * depth; // the road widens toward the camera
    final gap = roadHalf + w * 0.5;
    if ((fx - roadX).abs() >= gap) return fx.clamp(0.04, 0.96);
    final pushed = fx < roadX ? roadX - gap : roadX + gap;
    if (pushed < 0.04 || pushed > 0.96) {
      return (fx < roadX ? roadX + gap : roadX - gap).clamp(0.04, 0.96);
    }
    return pushed;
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
      final scale = 0.8 + 0.6 * p.depth; // nearer props are bigger
      final w = screen.width * s.width * scale;
      final h = w * aspect(assetFor(s.kind));
      final baseY = horizonY + (groundY - horizonY) * p.depth;
      p.rect = Rect.fromLTWH(screen.width * p.fx - w / 2, baseY - h, w, h);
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
    prop.flash = 1;
    // Directional impact: knocked away from where the shot landed. Light
    // things (signs) rock a lot, heavy ones (the truck) barely move.
    final dir = at.dx < prop.rect.center.dx ? 1.0 : -1.0;
    final give = switch (prop.kind) {
      PropKind.sign => 1.4,
      PropKind.cactus => 0.8,
      PropKind.window => 0.5,
      PropKind.barrel => 0.9,
      PropKind.vehicle => 0.2,
      PropKind.tumbleweed => 1.2,
    };
    prop.lean.impulse(dir * give * MotionPrefs.scale);
    if (prop.kind == PropKind.sign) prop.swing = 1;
    if (prop.rect.width > 0 && prop.holes.length < 8) {
      prop.holes.add(
        Offset(
          ((at.dx - prop.rect.left) / prop.rect.width).clamp(0.05, 0.95),
          ((at.dy - prop.rect.top) / prop.rect.height).clamp(0.05, 0.95),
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
      PropKind.window => 0.25,
      PropKind.sign => 0.15,
      _ => 0.08,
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
      p.lean.update(dt);
      p.flash = math.max(0, p.flash - dt * 12);
      p.swing = math.max(0, p.swing - dt * 0.8);
      if (p.broken && p.fall < 1) {
        p.fall = math.min(1, p.fall + dt * (p.kind.explodes ? 2.2 : 1.6));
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
    bool reducedFlashing = false,
  }) {
    final sorted = props.toList()
      ..sort((a, b) => a.rect.bottom.compareTo(b.rect.bottom));
    for (final p in sorted) {
      if (p.gone) continue;
      final r = p.rect;
      if (p.spec.backdropRect != null) {
        _drawBackdropDamage(canvas, p, r);
        continue;
      }
      final custom = image(assetFor(p.kind));
      if (custom == null && p.kind != PropKind.tumbleweed) continue;
      canvas.save();
      final m = MotionPrefs.scale;
      final wobble = math.sin(time * 40) * 1.5 * p.shake * m;
      canvas.translate(r.center.dx + wobble, r.bottom);
      // Rocks on its base after a hit (a damped spring, so it settles).
      if (!p.broken) canvas.rotate(p.lean.value * 0.12);
      // A light desert wind: gusty, slow and only for things that bend.
      final gust =
          (math.sin(time * 0.7 + p.windPhase) * 0.6 +
              math.sin(time * 1.9 + p.windPhase * 2) * 0.4) *
          m;
      var sx = 1.0, sy = 1.0;
      var tint = 0.0; // darkening as it takes damage
      switch (p.kind) {
        case PropKind.sign:
          final topple = p.broken ? p.fall * 1.35 : 0.0;
          canvas.rotate(
            math.sin(time * 6) * 0.12 * p.swing + topple + gust * 0.012,
          );
        case PropKind.cactus:
          if (p.broken) canvas.rotate(0.55 * p.fall); // droops, defeated
          if (!p.broken) {
            // Sways from the base in the wind (a skew, not a spin).
            canvas.transform(
              Float64List.fromList([
                1, 0, 0, 0, gust * 0.025, 1, 0, 0, //
                0, 0, 1, 0, 0, 0, 0, 1,
              ]),
            );
          }
          tint = p.damage * 0.3;
        case PropKind.tumbleweed:
          if (p.broken) {
            canvas.translate(p.fall * 400, -math.sin(p.fall * math.pi) * 40);
            canvas.rotate(p.fall * 12);
          }
        case PropKind.window:
          // The booth sags, then collapses into a heap of planks.
          if (p.broken) {
            sy = 1 - 0.45 * p.fall * p.fall;
            sx = 1 + 0.15 * p.fall;
            canvas.rotate(0.12 * p.fall);
          } else if (p.damage > 0) {
            canvas.rotate(0.03);
          }
          tint = p.damage * 0.35;
        case PropKind.vehicle:
          // Each hit knocks it a little lower: a flat tire, then a wreck.
          canvas.rotate(-0.025 * (p.kind.hp - p.hp));
          tint = p.damage * 0.45;
        case PropKind.barrel:
          break;
      }
      final dst = Rect.fromLTWH(-r.width / 2, -r.height, r.width, r.height);

      if (p.kind.explodes && p.broken) {
        // The barrel bursts: the explosion art swells up, then fades out.
        final burst = image('prop_barrel_burst');
        if (burst != null) {
          final s = 1.1 + 0.5 * p.fall;
          final bw = r.width * s * 1.4;
          final bh = bw * burst.height / burst.width;
          _image(
            canvas,
            burst,
            Rect.fromLTWH(-bw / 2, -bh, bw, bh),
            Paint()
              ..filterQuality = FilterQuality.medium
              ..color = Color.fromRGBO(255, 255, 255, 1 - p.fall * p.fall),
          );
        }
        canvas.restore();
        continue;
      }

      canvas.scale(sx, sy);
      final paint = Paint()..filterQuality = FilterQuality.medium;
      final flash = reducedFlashing ? p.flash * 0.3 : p.flash;
      if (flash > 0.01) {
        paint.colorFilter = ColorFilter.mode(
          Color.fromRGBO(255, 255, 255, (flash * 0.75).clamp(0.0, 0.75)),
          BlendMode.srcATop,
        );
      } else if (tint > 0.01) {
        paint.colorFilter = ColorFilter.mode(
          Color.fromRGBO(30, 16, 8, tint.clamp(0.0, 0.6)),
          BlendMode.srcATop,
        );
      }
      _image(
        canvas,
        p.kind == PropKind.tumbleweed ? tumbleweed : custom!,
        dst,
        paint,
      );
      if (p.kind == PropKind.sign && p.label != null) {
        _drawNotice(canvas, p.label!, dst);
      }
      _drawDamage(canvas, p, dst);
      if (p.kind == PropKind.vehicle && p.damage > 0.3) {
        _drawSmoke(canvas, dst, time, p.damage);
      }
      canvas.restore();
    }
  }

  /// Bullet holes plus spidering cracks that grow with damage.
  void _drawDamage(Canvas canvas, Prop p, Rect d) {
    if (p.holes.isEmpty) return;
    final crack = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = p.kind == PropKind.window || p.kind == PropKind.vehicle
          ? const Color(0xCCEAF4FF) // glass
          : const Color(0xB0201008); // wood / flesh
    for (var i = 0; i < p.holes.length; i++) {
      final h = p.holes[i];
      final c = Offset(d.left + d.width * h.dx, d.top + d.height * h.dy);
      final len = d.width * (0.06 + 0.08 * p.damage);
      for (var k = 0; k < 5; k++) {
        final a = (i * 1.7 + k * 1.26);
        final mid = c + Offset(math.cos(a), math.sin(a)) * len * 0.55;
        final end =
            mid + Offset(math.cos(a + 0.4), math.sin(a + 0.4)) * len * 0.5;
        canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy)
            ..lineTo(mid.dx, mid.dy)
            ..lineTo(end.dx, end.dy),
          crack,
        );
      }
      canvas.drawCircle(c, 2.8, Paint()..color = const Color(0xF0160A04));
    }
  }

  void _drawSmoke(Canvas canvas, Rect d, double time, double damage) {
    for (var i = 0; i < 4; i++) {
      final t = ((time * 0.35 + i / 4) % 1);
      // Rises, slows, drifts downwind as it cools, spreads and thins out.
      final rise = 1 - (1 - t) * (1 - t);
      final c = Offset(
        d.left + d.width * 0.28 + math.sin(time * 1.3 + i) * 6 + t * t * 34,
        d.top + d.height * 0.3 - rise * d.height * 0.9,
      );
      canvas.drawCircle(
        c,
        d.width * (0.05 + 0.13 * t),
        Paint()
          ..color = Color.fromRGBO(70, 66, 62, (0.45 * (1 - t) * damage))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }
  }

  /// A weathered paper notice nailed over the sign's painted board.
  void _drawNotice(Canvas canvas, String text, Rect d) {
    final board = Rect.fromLTWH(
      d.left + d.width * 0.12,
      d.top + d.height * 0.06,
      d.width * 0.72,
      d.height * 0.26,
    );
    canvas.save();
    canvas.translate(board.center.dx, board.center.dy);
    canvas.rotate(-0.12);
    final r = Rect.fromCenter(
      center: Offset.zero,
      width: board.width,
      height: board.height,
    );
    canvas.drawRect(
      r.shift(const Offset(2, 3)),
      Paint()..color = const Color(0x55000000),
    );
    canvas.drawRect(r, Paint()..color = const Color(0xFFF1E3C2));
    canvas.drawRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFF8A6A3E),
    );
    for (final n in [r.topLeft, r.topRight]) {
      canvas.drawCircle(
        n + Offset(n.dx < 0 ? 5 : -5, 5),
        2,
        Paint()..color = const Color(0xFF4A4A4A),
      );
    }
    final tp = _label(text, 20, const Color(0xFF7A1A10));
    final s = math.min(r.width * 0.86 / tp.width, r.height * 0.7 / tp.height);
    canvas.scale(s);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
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
    for (final h in p.holes) {
      final c = Offset(r.left + r.width * h.dx, r.top + r.height * h.dy);
      canvas.drawCircle(c, 3, Paint()..color = const Color(0xE61E1008));
    }
    if (p.kind == PropKind.window && p.damage > 0) {
      final crack = Paint()
        ..color = const Color(0xCCFFFFFF)
        ..strokeWidth = 1.2
        ..style = PaintingStyle.stroke;
      final c = r.center;
      final n = p.broken ? 9 : 4;
      for (var i = 0; i < n; i++) {
        final a = i / n * math.pi * 2 + 0.3;
        canvas.drawLine(
          c,
          c + Offset(math.cos(a), math.sin(a)) * r.width * 0.7,
          crack,
        );
      }
      if (p.broken) {
        canvas.drawRect(r, Paint()..color = const Color(0x55101820));
      }
    }
    if (p.kind == PropKind.sign && p.broken) {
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
}

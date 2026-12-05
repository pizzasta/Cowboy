import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/cache.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/painting.dart';

/// The Asset-Ready Sprite Loader.
///
/// Every visual first looks for `assets/images/<name>.png` (or .jpg). If it
/// isn't there yet, a labeled, stylized Canvas placeholder is drawn instead,
/// so the game always compiles and runs out of the box.
class GameArt {
  GameArt._();
  static final GameArt instance = GameArt._();

  static const List<String> names = [
    'bg_desert_sunset',
    'bg_fever',
    'title_patty',
    'patty_idle',
    'patty_shoot',
    'sidekick_alvie',
    'mount_pony',
    'burger_classic',
    'burger_double_bacon',
    'golden_curly_fry',
    'hazard_soggy_salad',
    'hazard_ranch_packet',
    'hazard_tumbleweed',
    'powerup_ghost_pepper',
    'boss_triple_decker',
    'boss_angry_customer',
    'event_ice_cream_machine',
    'unplug_switch',
    'alien_walk',
    'alien_tumble',
    'alien_trip',
    'alien_getup',
    'alien_think',
    'encounter_linda_antenna',
    'weapon_rusty_six_shooter',
    'weapon_ketchup_cannon',
    'weapon_mustard_repeater',
    'weapon_golden_spatula',
    'weapon_relish_scattergun',
    'weapon_secret_sauce_sprayer',
    'splat_ketchup',
    'splat_mustard',
    'splat_ranch_lens',
    'flying_pickle',
    'flying_lettuce',
    'flying_cheese',
    'ui_cowboy_hat_life',
    'icon_greasy_gold',
    'gold_sacks',
    'sign_score',
    'sign_wanted_gold',
    'fever_burger',
    'fever_burger_alt',
    'fever_double',
    'thrown_receipt',
    'thrown_bag',
    'thrown_ranch_cup',
    'thrown_fries',
    'thrown_ice_cream',
    'thrown_bolt',
    'badge_no_salads',
    'badge_burger_brawler',
    'badge_manager',
    'badge_ketchup_shaker',
    'drive_thru_speaker',
    'soft_dot',
    'hat_paper_crown',
    'hat_tin_foil',
    'hat_lettuce_wig',
    'hat_icon_paper_crown',
    'hat_icon_tin_foil',
    'hat_icon_lettuce_wig',
    'alvie_polaroid',
    'alvie_peek',
    'badge_cat_petter',
    'badge_perfect_order',
    'burger_taunt',
    'burger_taunt_damaged',
    'burger_taunt_defeated',
    'burger_foil',
    'burger_foil_damaged',
    'burger_foil_defeated',
    'slider_box',
    'slider_mini',
    'fx_foil',
    'fx_twig',
    'fx_casing',
    // Optional prop / location art (painted stand-ins otherwise)
    'prop_cactus',
    'prop_barrel',
    'prop_barrel_burst',
    'prop_vehicle',
    'prop_sign',
    'prop_booth',
    'bg_gas_station',
    'bg_county_fair',
    'encounter_linda',
    'encounter_linda_sunglasses',
    'encounter_linda_fever',
    'encounter_ufo',
    'encounter_vending',
    // "Meanwhile..." postcards between places, once the aliens have landed.
    'story_gas_station',
    'story_fair_judging',
    'story_fair_ride',
    // The extended story (Chapters 5-9): one painting per place, plus the
    // Motel's postcard.
    'bg_motel',
    'bg_grocery',
    'bg_area57',
    'bg_factory',
    'bg_corporate',
    'story_motel_pool',
    'story_grocery',
    'story_area57',
    'story_factory',
    'story_corporate',
    // Chapter 10 (secret): the Mothership, its breach, and its boss.
    'bg_mothership',
    'bg_mothership_breach',
    'key_art', // the title screen painting (lib/ui/key_art.dart)
    'story_mothership',
    'boss_final_pickle',
    // The After-Hours Special: the fair by night, glow-in-the-dark food.
    'bg_fair_night',
    'glow_burger',
    'glow_salad',
    // The living background: soft cloud sprites (see Ambience).
    'amb_cloud_1',
    'amb_cloud_2',
    'amb_cloud_3',
    // Optional animation frames (used automatically when present)
    'patty_idle_blink',
    'sidekick_alvie_blink',
    'sidekick_alvie_unimpressed',
    'sidekick_alvie_body',
    'sidekick_alvie_body_blink',
    'sidekick_alvie_body_unimpressed',
    'sidekick_alvie_tail',
    'sidekick_alvie_ear_left',
    'sidekick_alvie_ear_right',
    'sidekick_alvie_brim',
    'encounter_linda_blink',
    'encounter_linda_walk_1',
    'encounter_linda_walk_2',
    'encounter_linda_walk_3',
    'encounter_linda_walk_4',
    'encounter_linda_sunglasses_walk_1',
    'encounter_linda_sunglasses_walk_2',
    'encounter_linda_sunglasses_walk_3',
    'encounter_linda_sunglasses_walk_4',
    'encounter_linda_graze',
    // Optional outfit art (falls back to a color treatment)
    'patty_idle_ranch',
    'patty_shoot_ranch',
    'patty_idle_sepiaSheriff',
    'patty_shoot_sepiaSheriff',
    'patty_idle_outlaw',
    'patty_shoot_outlaw',
    'patty_idle_night',
    'patty_shoot_night',
    'patty_idle_ketchupApron',
    'patty_shoot_ketchupApron',
    'patty_idle_manager',
    'patty_shoot_manager',
    'patty_idle_salad',
    'patty_shoot_salad',
    'patty_idle_accounting',
    'patty_shoot_accounting',
    'patty_idle_goldenHour',
    'patty_shoot_goldenHour',
  ];

  final Map<String, ui.Image> _images = {};
  final Set<String> _custom = {};

  bool _ready = false;
  bool get isLoaded => _ready;

  /// True when a real PNG/JPG with this name is bundled.
  bool hasCustom(String name) => _custom.contains(name);

  ui.Image operator [](String name) {
    final image = _images[name];
    if (image == null) {
      throw StateError('Unknown art "$name". Add it to GameArt.names.');
    }
    return image;
  }

  /// 0..1 while [load] runs (the loading screen's bar).
  final ValueNotifier<double> progress = ValueNotifier(0);

  Future<void> load(Images images, Iterable<String> assetList) async {
    _ready = false;
    progress.value = 0;
    final bundled = assetList.toSet();
    // Bounded parallel decoding avoids serial startup waits without launching
    // every large texture decode at once.
    for (var i = 0; i < names.length; i += 3) {
      await Future.wait(
        names.skip(i).take(3).map((name) => _loadOne(images, bundled, name)),
      );
      progress.value = math.min(1, (i + 3) / names.length);
    }
    _ready = true;
  }

  Future<void> _loadOne(Images images, Set<String> bundled, String name) async {
    // A reload starts fresh: nothing is "custom" until it loads again.
    _custom.remove(name);
    String? found;
    for (final ext in const ['png', 'jpg', 'jpeg', 'webp']) {
      if (bundled.contains('assets/images/$name.$ext')) {
        found = '$name.$ext';
        break;
      }
    }
    if (found != null) {
      try {
        _images[name] = await images.load(found);
        _custom.add(name);
        return;
      } catch (_) {
        // fall through to the placeholder
      }
    }
    if (name.startsWith('patty_idle_') ||
        name.startsWith('patty_shoot_') ||
        name.startsWith('prop_') ||
        name.startsWith('sidekick_alvie_') ||
        name == 'bg_gas_station' ||
        name.startsWith('encounter_') ||
        name.startsWith('story_') ||
        name.startsWith('glow_') ||
        name.startsWith('amb_') ||
        name == 'bg_fair_night' ||
        const {
          'bg_motel',
          'bg_grocery',
          'bg_area57',
          'bg_factory',
          'bg_corporate',
          'bg_mothership',
          'bg_mothership_breach',
          'boss_final_pickle',
          'key_art',
        }.contains(name) ||
        name == 'bg_county_fair') {
      _images.remove(name);
      return; // optional art has no placeholder
    }
    _images[name] = await Placeholders.draw(name);
  }
}

/// Stylized stand-in art, drawn with Canvas.
class Placeholders {
  Placeholders._();

  static Future<ui.Image> draw(String name) {
    switch (name) {
      case 'bg_desert_sunset':
        return _render(750, 1624, _background);
      case 'bg_fever':
        return _render(750, 1624, _feverBackground);
      case 'soft_dot':
        return _render(32, 32, (c, s) {
          c.drawCircle(
            Offset(s.width / 2, s.height / 2),
            s.width / 2,
            Paint()
              ..shader = ui.Gradient.radial(
                Offset(s.width / 2, s.height / 2),
                s.width / 2,
                [const Color(0xFFFFFFFF), const Color(0x00FFFFFF)],
              ),
          );
        });
      case 'splat_ketchup':
        return _render(
          160,
          160,
          (c, s) => _splat(c, s, const Color(0xFFB80A0A), 1.3),
        );
      case 'splat_mustard':
        return _render(
          160,
          160,
          (c, s) => _splat(c, s, const Color(0xFFFAC70D), 2.1),
        );
      case 'splat_ranch_lens':
        return _render(260, 260, (c, s) {
          _splat(c, s, const Color(0xFFF7F2DC), 3.7);
          final herbs = Paint()..color = const Color(0xCC6E8A45);
          for (var i = 0; i < 22; i++) {
            c.drawCircle(
              Offset(70 + 120 * _hash(i * 1.9), 70 + 120 * _hash(i * 3.1)),
              2.5,
              herbs,
            );
          }
          c.drawOval(
            Rect.fromLTWH(80, 80, 60, 30),
            Paint()..color = const Color(0x66FFFFFF),
          );
        });
      case 'event_ice_cream_machine':
        return _render(220, 300, _iceCreamMachine);
      case 'unplug_switch':
        return _render(110, 110, _unplugSwitch);
      case 'thrown_ice_cream':
        return _render(96, 84, (c, s) {
          _splat(c, s, const Color(0xFFFFFAEB), 0.4);
          c.drawRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(34, 40, 9, 34),
              const Radius.circular(4.5),
            ),
            Paint()..color = const Color(0xFFFFFAEB),
          );
        });
      case 'thrown_bolt':
        return _render(60, 60, (c, s) {
          final hex = Path();
          for (var i = 0; i < 6; i++) {
            final a = i / 6 * 2 * math.pi;
            final p = Offset(30 + math.cos(a) * 26, 30 + math.sin(a) * 26);
            i == 0 ? hex.moveTo(p.dx, p.dy) : hex.lineTo(p.dx, p.dy);
          }
          hex.close();
          c.drawPath(
            hex,
            Paint()
              ..shader = ui.Gradient.linear(Offset.zero, const Offset(60, 60), [
                const Color(0xFFD0D4DC),
                const Color(0xFF60656E),
              ]),
          );
          c.drawCircle(
            const Offset(30, 30),
            11,
            Paint()..color = const Color(0xFF383B42),
          );
        });
      case 'drive_thru_speaker':
        return _render(200, 300, _speaker);
      case 'weapon_golden_spatula':
        return _render(200, 160, (c, s) {
          final gold = Paint()
            ..shader = ui.Gradient.linear(Offset.zero, const Offset(200, 160), [
              const Color(0xFFFFE58A),
              const Color(0xFFC8901E),
            ]);
          c.save();
          c.translate(100, 80);
          c.rotate(-0.5);
          c.drawRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(-90, -8, 90, 16),
              const Radius.circular(8),
            ),
            Paint()..color = const Color(0xFF5A3A1A),
          );
          c.drawRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(-4, -34, 84, 68),
              const Radius.circular(10),
            ),
            gold,
          );
          for (var i = 0; i < 3; i++) {
            c.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(14.0 + i * 20, -22, 8, 44),
                const Radius.circular(4),
              ),
              Paint()..color = const Color(0x66704A10),
            );
          }
          c.restore();
        });
      case 'badge_ketchup_shaker':
        return _render(180, 180, (c, s) {
          _star(c, const Offset(90, 90), 86, 44, const Color(0xFFD9A83A));
          c.drawCircle(
            const Offset(90, 90),
            46,
            Paint()..color = const Color(0xFF8B1C12),
          );
          _label(c, s, '🥫', 44, dy: -10);
          _label(c, s, 'SHAKER', 15, dy: 34, color: const Color(0xFFFFF0D0));
        });
      case 'fx_twig':
        return _render(48, 10, (c, s) {
          c.drawLine(
            const Offset(3, 6),
            const Offset(45, 4),
            Paint()
              ..color = const Color(0xFF7A5530)
              ..strokeWidth = 3
              ..strokeCap = StrokeCap.round,
          );
          c.drawLine(
            const Offset(24, 5),
            const Offset(34, 1),
            Paint()
              ..color = const Color(0xFF8C6640)
              ..strokeWidth = 2
              ..strokeCap = StrokeCap.round,
          );
        });
      case 'fx_casing':
        return _render(24, 10, (c, s) {
          c.drawRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(1, 1, 22, 8),
              const Radius.circular(3),
            ),
            Paint()
              ..shader = ui.Gradient.linear(
                Offset.zero,
                const Offset(0, 10),
                const [Color(0xFFFFE6A0), Color(0xFFC8901E), Color(0xFF7A5210)],
                const [0, 0.5, 1],
              ),
          );
        });
      case 'fx_foil':
        // A crumpled scrap of foil.
        return _render(40, 40, (c, s) {
          final shard = Path()
            ..moveTo(4, 10)
            ..lineTo(30, 2)
            ..lineTo(38, 24)
            ..lineTo(18, 38)
            ..lineTo(2, 28)
            ..close();
          c.drawPath(
            shard,
            Paint()
              ..shader = ui.Gradient.linear(
                const Offset(0, 0),
                const Offset(40, 40),
                const [Color(0xFFF4F6FA), Color(0xFF9AA2AE), Color(0xFFE2E6EC)],
                const [0, 0.5, 1],
              ),
          );
          c.drawPath(
            shard,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5
              ..color = const Color(0xFF5A606A),
          );
        });
      case 'badge_perfect_order':
        return _render(180, 180, (c, s) {
          c.drawCircle(
            const Offset(90, 90),
            84,
            Paint()..color = const Color(0xFFE6B23A),
          );
          c.drawCircle(
            const Offset(90, 90),
            70,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 5
              ..color = const Color(0xFF8A5E12),
          );
          _label(c, s, 'PERFECT', 24, dy: -14, color: const Color(0xFF5A3A08));
          _label(c, s, 'ORDER', 24, dy: 16, color: const Color(0xFF5A3A08));
        });
      case 'badge_cat_petter':
        return _render(180, 180, (c, s) {
          _star(c, const Offset(90, 90), 86, 44, const Color(0xFFD9A83A));
          c.drawCircle(
            const Offset(90, 90),
            46,
            Paint()..color = const Color(0xFF3A2A1A),
          );
          _label(c, s, '😎', 44, dy: -10);
          _label(c, s, 'PETTER', 15, dy: 34, color: const Color(0xFFFFF0D0));
        });
      default:
        return _render(200, 170, (c, s) => _labeled(c, s, name));
    }
  }

  // MARK: helpers

  static Future<ui.Image> _render(
    int w,
    int h,
    void Function(Canvas, Size) paint,
  ) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    paint(canvas, Size(w.toDouble(), h.toDouble()));
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(w, h);
    } finally {
      picture.dispose();
    }
  }

  static double _hash(double x) {
    final v = math.sin(x * 12.9898) * 43758.5453;
    return v - v.floorToDouble();
  }

  static void _label(
    Canvas c,
    Size s,
    String text,
    double size, {
    double dy = 0,
    Color color = const Color(0xFFFFFFFF),
    String? font,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          color: color,
          fontFamily: font,
          fontWeight: FontWeight.bold,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: s.width - 8);
    tp.paint(
      c,
      Offset((s.width - tp.width) / 2, (s.height - tp.height) / 2 + dy),
    );
  }

  static const Map<String, (String, Color)> _looks = {
    'patty_idle': ('🤠', Color(0xFFA51E19)),
    'patty_shoot': ('🤠', Color(0xFFA51E19)),
    'title_patty': ('🤠', Color(0xFFA51E19)),
    'sidekick_alvie': ('🐈', Color(0xFF7A5A3A)),
    'mount_pony': ('🐴', Color(0xFF8A5A2A)),
    'burger_classic': ('🍔', Color(0xFFC9772E)),
    'burger_double_bacon': ('🍔', Color(0xFF9A4A1E)),
    'golden_curly_fry': ('🍟', Color(0xFFE0A21E)),
    'hazard_soggy_salad': ('🥗', Color(0xFF6E8A45)),
    'hazard_ranch_packet': ('🥛', Color(0xFFD8D2C0)),
    'hazard_tumbleweed': ('🌾', Color(0xFF8A6238)),
    'powerup_ghost_pepper': ('🌶️', Color(0xFFD23A10)),
    'boss_triple_decker': ('🍔', Color(0xFF7A3A12)),
    'boss_angry_customer': ('😡', Color(0xFFB8486A)),
    'alien_walk': ('👽', Color(0xFF7DB86A)),
    'alien_tumble': ('👽', Color(0xFF7DB86A)),
    'alien_trip': ('👽', Color(0xFF7DB86A)),
    'alien_getup': ('👽', Color(0xFF7DB86A)),
    'alien_think': ('👽', Color(0xFF7DB86A)),
    'encounter_linda_antenna': ('🐄', Color(0xFFEDE6D6)),
    'weapon_rusty_six_shooter': ('🤠', Color(0xFF7A4A2E)),
    'weapon_ketchup_cannon': ('🍅', Color(0xFFB81E14)),
    'weapon_mustard_repeater': ('🌭', Color(0xFFD9B21E)),
    'flying_pickle': ('🥒', Color(0xFF5A7A1E)),
    'flying_lettuce': ('🥬', Color(0xFF4AA02A)),
    'flying_cheese': ('🧀', Color(0xFFF0B21E)),
    'ui_cowboy_hat_life': ('🤠', Color(0xFFB8281E)),
    'icon_greasy_gold': ('🪙', Color(0xFFD9A83A)),
    'gold_sacks': ('💰', Color(0xFF9A7A4A)),
    'sign_score': ('SCORE', Color(0xFF8A5A2A)),
    'sign_wanted_gold': ('WANTED: GOLD', Color(0xFF8A5A2A)),
    'fever_burger': ('🍔', Color(0xFFC03AD0)),
    'fever_burger_alt': ('🍔', Color(0xFFD03A90)),
    'fever_double': ('👁️', Color(0xFF9A3AD0)),
    'thrown_receipt': ('🧾', Color(0xFFE8E2D0)),
    'thrown_bag': ('🛍️', Color(0xFFB8925A)),
    'thrown_ranch_cup': ('🥛', Color(0xFFD8D2C0)),
    'thrown_fries': ('🍟', Color(0xFFE0A21E)),
    'badge_no_salads': ('🥗', Color(0xFFD9A83A)),
    'badge_burger_brawler': ('🍔', Color(0xFFD9A83A)),
    'badge_manager': ('📛', Color(0xFFD9A83A)),
    'hat_paper_crown': ('👑', Color(0x00000000)),
    'hat_tin_foil': ('🎩', Color(0x00000000)),
    'hat_lettuce_wig': ('🥬', Color(0x00000000)),
    'hat_icon_paper_crown': ('👑', Color(0xFFD9A83A)),
    'hat_icon_tin_foil': ('🎩', Color(0xFF9AA0A8)),
    'hat_icon_lettuce_wig': ('🥬', Color(0xFF4AA02A)),
    'alvie_polaroid': ('🐈', Color(0xFFEDE6D6)),
    'alvie_peek': ('🐈', Color(0xFF7A5A3A)),
  };

  /// Generic labeled placeholder: rounded tile + emoji + asset name.
  static void _labeled(Canvas c, Size s, String name) {
    final look = _looks[name] ?? ('❓', const Color(0xFF666666));
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(6, 6, s.width - 12, s.height - 12),
      const Radius.circular(26),
    );
    c.drawRRect(rect, Paint()..color = look.$2.withValues(alpha: 0.85));
    c.drawRRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0xFF2A1A0A),
    );
    _label(c, s, look.$1, look.$1.length > 3 ? 22 : 64, dy: -14);
    _label(c, s, name, 13, dy: 52, color: const Color(0xFFFFF4DC));
  }

  static void _splat(Canvas c, Size s, Color color, double seed) {
    final center = Offset(s.width / 2, s.height / 2);
    final radius = s.width * 0.3;
    final pts = <Offset>[];
    for (var i = 0; i < 16; i++) {
      final a = i / 16 * 2 * math.pi;
      final r = radius * (0.6 + 0.4 * (math.sin(i * 2.7 + seed)).abs());
      pts.add(center + Offset(math.cos(a) * r, math.sin(a) * r));
    }
    final path = Path();
    Offset mid(Offset a, Offset b) =>
        Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
    final start = mid(pts.last, pts.first);
    path.moveTo(start.dx, start.dy);
    for (var i = 0; i < pts.length; i++) {
      final m = mid(pts[i], pts[(i + 1) % pts.length]);
      path.quadraticBezierTo(pts[i].dx, pts[i].dy, m.dx, m.dy);
    }
    path.close();
    final paint = Paint()..color = color;
    c.drawPath(path, paint);
    for (var i = 0; i < 7; i++) {
      final a = _hash(seed + i) * 2 * math.pi;
      final d = radius * (1.1 + 0.4 * _hash(seed * 2 + i));
      c.drawCircle(
        center + Offset(math.cos(a) * d, math.sin(a) * d),
        3 + 5 * _hash(seed * 3 + i),
        paint,
      );
    }
    c.drawOval(
      Rect.fromCenter(
        center: center - Offset(radius * 0.2, radius * 0.25),
        width: radius * 0.5,
        height: radius * 0.3,
      ),
      Paint()..color = const Color(0x59FFFFFF),
    );
  }

  static void _star(
    Canvas c,
    Offset center,
    double outer,
    double inner,
    Color color,
  ) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final r = i.isEven ? outer : inner;
      final p = center + Offset(math.cos(a) * r, math.sin(a) * r);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    c.drawPath(path, Paint()..color = color);
  }

  static void _background(Canvas c, Size s) {
    final horizon = s.height * 0.42;
    c.drawRect(
      Rect.fromLTWH(0, 0, s.width, horizon),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, horizon),
          const [
            Color(0xFF29142F),
            Color(0xFF8C2E3D),
            Color(0xFFF27A38),
            Color(0xFFFFC77A),
          ],
          const [0, 0.45, 0.82, 1],
        ),
    );
    c.drawCircle(
      Offset(s.width / 2, horizon - 70),
      s.width * 0.11,
      Paint()..color = const Color(0xFFFFEBAD),
    );
    c.drawRect(
      Rect.fromLTWH(0, horizon, s.width, s.height - horizon),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, horizon),
          Offset(0, s.height),
          const [Color(0xFFCC804D), Color(0xFF5C3019)],
        ),
    );
    final road = Path()
      ..moveTo(s.width * 0.47, horizon)
      ..lineTo(s.width * 0.53, horizon)
      ..lineTo(s.width * 1.05, s.height)
      ..lineTo(-s.width * 0.05, s.height)
      ..close();
    c.drawPath(road, Paint()..color = const Color(0xFFB88A60));
  }

  static void _feverBackground(Canvas c, Size s) {
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, s.height),
          const [
            Color(0xFF12052A),
            Color(0xFF731491),
            Color(0xFFFF598C),
            Color(0xFFFFB34D),
            Color(0xFF8C2673),
          ],
          const [0, 0.3, 0.55, 0.62, 1],
        ),
    );
    final star = Paint()..color = const Color(0xFFFFF0FF);
    for (var i = 0; i < 160; i++) {
      c.drawCircle(
        Offset(s.width * _hash(i * 1.7), s.height * 0.6 * _hash(i * 2.9)),
        1.2 + 1.5 * _hash(i * 4.3),
        star,
      );
    }
  }

  static void _iceCreamMachine(Canvas c, Size s) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(44, 8, 132, 42),
        const Radius.circular(8),
      ),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, 8),
          const Offset(0, 50),
          const [Color(0xFFDCDEE6), Color(0xFF737885)],
        ),
    );
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(18, 44, 184, 228),
      const Radius.circular(14),
    );
    c.drawRRect(
      body,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, 44),
          const Offset(0, 272),
          const [Color(0xFFEBEDF2), Color(0xFF9EA3AD), Color(0xFF666B75)],
          const [0, 0.5, 1],
        ),
    );
    c.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFF333338),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(42, 62, 136, 46),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0xFF0D0D10),
    );
    _label(
      c,
      const Size(220, 170),
      'ERR 0x1CE',
      22,
      dy: 0,
      color: const Color(0xFFFF2A1A),
      font: 'CourierPrime',
    );
    c.drawOval(
      const Rect.fromLTWH(140, 118, 50, 36),
      Paint()..color = const Color(0x8C1A1410),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(94, 140, 32, 46),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0xFF4D4F57),
    );
    final cream = Paint()..color = const Color(0xFFFFFAEB);
    c.drawOval(const Rect.fromLTWH(86, 184, 48, 36), cream);
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(98, 210, 10, 30),
        const Radius.circular(5),
      ),
      cream,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(40, 250, 140, 18),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xFF2E2E33),
    );
    final feet = Paint()..color = const Color(0xFF26262B);
    c.drawRect(const Rect.fromLTWH(30, 270, 22, 22), feet);
    c.drawRect(const Rect.fromLTWH(168, 270, 22, 22), feet);
  }

  static void _unplugSwitch(Canvas c, Size s) {
    final center = Offset(s.width / 2, s.height / 2);
    c.drawCircle(
      center,
      s.width / 2,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          s.width / 2,
          const [Color(0xE6FF261A), Color(0x59FF1A0D), Color(0x00FF0000)],
          const [0, 0.55, 1],
        ),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(33, 20, 44, 64),
        const Radius.circular(7),
      ),
      Paint()..color = const Color(0xFF1F1F24),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(40, 27, 30, 28),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xFFF21F14),
    );
    _label(
      c,
      Size(s.width, s.height + 64),
      'UNPLUG!',
      13,
      color: const Color(0xFFFFFFFF),
      font: 'Rye',
    );
  }

  static void _speaker(Canvas c, Size s) {
    c.drawRect(
      const Rect.fromLTWH(90, 160, 20, 140),
      Paint()..color = const Color(0xFF38383D),
    );
    final box = RRect.fromRectAndRadius(
      const Rect.fromLTWH(26, 14, 148, 160),
      const Radius.circular(18),
    );
    c.drawRRect(
      box,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, 14),
          const Offset(0, 174),
          const [Color(0xFF525C57), Color(0xFF292E2B)],
        ),
    );
    c.drawRRect(
      box,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0xFF141414),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(40, 26, 120, 26),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xFFFAC726),
    );
    final tp = TextPainter(
      text: const TextSpan(
        text: 'ORDER HERE',
        style: TextStyle(
          fontSize: 14,
          color: Color(0xFF26190D),
          fontFamily: 'Rye',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(100 - tp.width / 2, 39 - tp.height / 2));
    final hole = Paint()..color = const Color(0xFF0D0D0D);
    for (var row = 0; row < 6; row++) {
      for (var col = 0; col < 8; col++) {
        c.drawCircle(Offset(50.0 + col * 14, 70.0 + row * 14), 4, hole);
      }
    }
    c.drawCircle(
      const Offset(156, 160),
      9,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(156, 160), 12, const [
          Color(0xFFFF3326),
          Color(0x00FF1A0D),
        ]),
    );
  }
}

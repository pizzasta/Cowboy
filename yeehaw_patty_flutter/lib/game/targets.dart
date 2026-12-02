/// Burger & target art hooks.
///
/// Every target kind has up to three looks: [TargetLook.normal],
/// [TargetLook.damaged] (e.g. the Double Bacon Melt after its foil is ripped)
/// and [TargetLook.defeated] (the X-eyed corpse that slumps and fades).
/// Missing looks fall back gracefully: defeated -> damaged -> normal.
///
/// Sprites are plain transparent PNGs in `assets/images/` with no labels or
/// backgrounds baked in. Drop in a file with the same name to re-skin.
library;

import 'components/target.dart';

export 'components/target.dart';

enum TargetLook { normal, damaged, defeated }

class TargetSprites {
  const TargetSprites(this.normal, {this.damaged, this.defeated});

  final String normal;
  final String? damaged;
  final String? defeated;

  String assetFor(TargetLook look) => switch (look) {
    TargetLook.normal => normal,
    TargetLook.damaged => damaged ?? normal,
    TargetLook.defeated => defeated ?? damaged ?? normal,
  };

  /// The Pickle Taunt: what a Classic Burger wears while it sticks its pickle out.
  static const pickleTaunt = TargetSprites(
    'burger_taunt',
    damaged: 'burger_taunt_damaged',
    defeated: 'burger_taunt_defeated',
  );

  static const Map<TargetKind, TargetSprites> byKind = {
    TargetKind.classic: TargetSprites('burger_classic'),
    TargetKind.doubleBacon: TargetSprites(
      'burger_foil',
      damaged: 'burger_foil_damaged',
      defeated: 'burger_foil_defeated',
    ),
    TargetKind.sliderBox: TargetSprites('slider_box'),
    TargetKind.miniSlider: TargetSprites(
      'slider_mini',
      defeated: 'burger_taunt_defeated',
    ),
    TargetKind.ninetyNine: TargetSprites(
      'burger_classic',
      defeated: 'burger_taunt_defeated',
    ),
  };

  static TargetSprites of(TargetKind kind) =>
      byKind[kind] ?? const TargetSprites('burger_classic');
}

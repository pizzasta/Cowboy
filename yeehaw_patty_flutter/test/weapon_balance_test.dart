import 'package:flutter_test/flutter_test.dart';
import 'package:yeehaw_patty/game/game_data.dart';

void main() {
  test('ketchup trades speed for stronger boss damage', () {
    final starter = Weapon.rustySixShooter;
    final ketchup = Weapon.ketchupCannon;
    expect(ketchup.bossDamage, 2);
    expect(ketchup.cooldown, greaterThan(starter.cooldown));
    expect(
      ketchup.bossDamage / ketchup.cooldown,
      greaterThan(starter.bossDamage / starter.cooldown),
    );
    expect(ketchup.heatPerShot, lessThan(0.045));
  });

  test('mustard remains the fastest weapon', () {
    for (final weapon in Weapon.values) {
      if (weapon != Weapon.mustardRepeater) {
        expect(Weapon.mustardRepeater.cooldown, lessThan(weapon.cooldown));
      }
    }
  });

  test('spatula never clogs and hits hardest; mustard is the precise one', () {
    expect(Weapon.goldenSpatula.canClog, isFalse);
    for (final weapon in Weapon.values) {
      if (weapon != Weapon.goldenSpatula) {
        expect(Weapon.goldenSpatula.knockback, greaterThan(weapon.knockback));
      }
      if (weapon != Weapon.mustardRepeater) {
        expect(
          Weapon.mustardRepeater.burgerAimBonus,
          greaterThan(weapon.burgerAimBonus),
        );
      }
    }
    expect(Weapon.rustySixShooter.burgerAimBonus, 0);
    expect(Weapon.ketchupCannon.bossDamage, 2);
  });

  test('prices follow the simulated economy (docs/AUDIT_REPORT.md)', () {
    final shop = Weapon.values.where((w) => w.earnedBy == null);
    expect(shop.map((w) => w.cost).toList(), [0, 120, 550, 1500]);
  });

  test('story weapons are earned by clearing a chapter, never sold, and '
      'never out-do a shop weapon at its own job', () {
    final story = Weapon.values.where((w) => w.earnedBy != null).toList();
    expect(story, [Weapon.relishScattergun, Weapon.secretSauceSprayer]);
    for (final w in story) {
      expect(w.cost, 0);
      expect(w.earnedBy!.isExpansion, isTrue);
      expect(w.bossDamage, 1);
    }
    // The Sauce Sprayer is forgiving, but the Mustard Repeater stays the
    // precise one and the fastest; the spatula still hits hardest.
    expect(
      Weapon.secretSauceSprayer.burgerAimBonus,
      greaterThan(Weapon.ketchupCannon.burgerAimBonus),
    );
    expect(Weapon.secretSauceSprayer.heatPerShot, lessThan(0.02));
    expect(Weapon.relishScattergun.canClog, isTrue);
  });
}

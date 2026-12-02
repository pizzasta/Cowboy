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

  test('spatula offers reliability and the largest aim bonus', () {
    expect(Weapon.goldenSpatula.canClog, isFalse);
    for (final weapon in Weapon.values) {
      if (weapon != Weapon.goldenSpatula) {
        expect(
          Weapon.goldenSpatula.burgerAimBonus,
          greaterThan(weapon.burgerAimBonus),
        );
        expect(Weapon.goldenSpatula.knockback, greaterThan(weapon.knockback));
      }
    }
    expect(Weapon.rustySixShooter.burgerAimBonus, 0);
  });

  test('existing weapon prices are unchanged', () {
    expect(Weapon.values.map((w) => w.cost).toList(), [0, 50, 180, 400]);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/save_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final paid = Weapon.values.firstWhere((w) => w.cost > 0);

  Future<GameData> fresh(int gold) async {
    SharedPreferences.setMockInitialValues({SaveManager.kGold: gold});
    final data = await GameData.forTest();
    addTearDown(data.dispose);
    return data;
  }

  test('starter weapon is free and equipped on a fresh save', () async {
    final data = await fresh(0);
    expect(data.isUnlocked(Weapon.rustySixShooter), isTrue);
    expect(data.equipped, Weapon.rustySixShooter);
    expect(data.purchase(Weapon.rustySixShooter), isTrue);
    expect(data.greasyGold, 0);
  });

  test('insufficient gold cannot unlock or equip a weapon', () async {
    final data = await fresh(paid.cost - 1);
    expect(data.canAfford(paid), isFalse);
    expect(data.purchase(paid), isFalse);
    data.equip(paid);
    expect(data.isUnlocked(paid), isFalse);
    expect(data.equipped, Weapon.rustySixShooter);
    expect(data.greasyGold, paid.cost - 1);
  });

  test('exact balance buys a weapon and never charges twice', () async {
    final data = await fresh(paid.cost);
    expect(data.purchase(paid), isTrue);
    expect(data.greasyGold, 0);
    expect(data.isUnlocked(paid), isTrue);
    expect(data.equipped, paid);
    data.equip(Weapon.rustySixShooter);
    expect(data.purchase(paid), isTrue);
    expect(data.greasyGold, 0);
    expect(data.equipped, paid);
  });

  test('purchase and remaining gold survive reload', () async {
    final data = await fresh(paid.cost + 37);
    expect(data.purchase(paid), isTrue);
    final reopened = await GameData.forTest();
    addTearDown(reopened.dispose);
    expect(reopened.greasyGold, 37);
    expect(reopened.isUnlocked(paid), isTrue);
    expect(reopened.equipped, paid);
  });

  test('invalid saved equipment falls back to starter', () async {
    SharedPreferences.setMockInitialValues({
      SaveManager.kEquippedWeapon: paid.name,
    });
    final data = await GameData.forTest();
    addTearDown(data.dispose);
    expect(data.isUnlocked(paid), isFalse);
    expect(data.equipped, Weapon.rustySixShooter);
  });

  test('run rewards accumulate without deducting negative rewards', () async {
    final data = await fresh(10);
    data.recordRun(score: 100, gold: 25, wave: 2);
    expect(data.greasyGold, 35);
    data.recordRun(score: 50, gold: -20, wave: 1);
    expect(data.greasyGold, 35);
    expect(data.highScore, 100);
    final reopened = await GameData.forTest();
    addTearDown(reopened.dispose);
    expect(reopened.greasyGold, 35);
    expect(reopened.highScore, 100);
  });
}

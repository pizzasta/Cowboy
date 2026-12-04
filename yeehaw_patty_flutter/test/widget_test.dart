import 'package:flutter_test/flutter_test.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/main.dart';
import 'package:yeehaw_patty/ui/key_art_stage.dart';

void main() {
  SoundManager.enabled = false; // no audio plugin in tests

  group('GameData', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('starts with the Rusty Six-Shooter and nothing else', () async {
      final data = await GameData.load();
      expect(data.unlocked, {Weapon.rustySixShooter});
      expect(data.equipped, Weapon.rustySixShooter);
      expect(data.hasSeenIntro, isFalse);
      expect(data.hasCompletedTutorial, isFalse);
    });

    test('runs bank Greasy Gold and track the high score', () async {
      final data = await GameData.load();
      expect(data.recordRun(score: 120, gold: 30), isTrue);
      expect(data.recordRun(score: 80, gold: 25), isFalse);
      expect(data.highScore, 120);
      expect(data.greasyGold, 55);
    });

    test('the shop refuses broke cowgirls and equips purchases', () async {
      final data = await GameData.load();
      expect(data.purchase(Weapon.ketchupCannon), isFalse);
      data.recordRun(score: 0, gold: 130);
      expect(data.purchase(Weapon.ketchupCannon), isTrue);
      expect(data.greasyGold, 10);
      expect(data.equipped, Weapon.ketchupCannon);
      final reloaded = await GameData.load();
      expect(reloaded.isUnlocked(Weapon.ketchupCannon), isTrue);
    });

    test('badges unlock once', () async {
      final data = await GameData.load();
      expect(data.unlockBadge(Badge.burgerBrawler), isTrue);
      expect(data.unlockBadge(Badge.burgerBrawler), isFalse);
    });

    test('hats unlock for free and equip, lifetime stats persist', () async {
      final data = await GameData.load();
      data.equipHat(Hat.tinFoil); // locked: ignored
      expect(data.equippedHat, isNull);
      expect(data.unlockHat(Hat.tinFoil), isTrue);
      expect(data.unlockHat(Hat.tinFoil), isFalse);
      data.equipHat(Hat.tinFoil);
      data.bump(Stat.saladsShot, 5);
      data.recordWave(7);
      data.recordWave(3);
      final reloaded = await GameData.load();
      expect(reloaded.equippedHat, Hat.tinFoil);
      expect(reloaded.stat(Stat.saladsShot), 5);
      expect(reloaded.highestWave, 7);
    });

    test('runs are counted for the once-only rate prompt', () async {
      final data = await GameData.load();
      for (var i = 0; i < 3; i++) {
        data.completeRun();
      }
      expect(data.completeRun(), 4);
      expect(data.ratePromptDone, isFalse);
      data.markRatePromptDone();
      expect((await GameData.load()).ratePromptDone, isTrue);
    });

    test('the Golden Spatula never clogs; condiment guns do', () {
      expect(Weapon.goldenSpatula.canClog, isFalse);
      expect(Weapon.ketchupCannon.canClog, isTrue);
      expect(Weapon.mustardRepeater.canClog, isTrue);
    });
  });

  testWidgets('boots to the Drive-Thru Menu title screen', (tester) async {
    SharedPreferences.setMockInitialValues({'yp.hasSeenIntro': true});
    final data = await GameData.load();
    await tester.runAsync(() async {
      await tester.pumpWidget(YeehawPattyApp(data: data));
      for (
        var i = 0;
        i < 40 && find.text('PULL UP TO THE WINDOW').evaluate().isEmpty;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));
      }
    });
    expect(find.text('PULL UP TO THE WINDOW'), findsOneWidget);
    expect(find.text('WEAPON SHOP'), findsOneWidget);
    expect(find.text('BADGES'), findsOneWidget);
    expect(find.text('SETTINGS'), findsOneWidget);
    // Over the title painting, which lies under the whole window.
    expect(find.byType(KeyArtStage), findsOneWidget);
    expect(find.text('COWGIRL vs. CHEESEBURGER'), findsWidgets);
  });
}

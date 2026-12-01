import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/main.dart';

void main() {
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
      data.recordRun(score: 0, gold: 60);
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
        i < 40 && find.text('PULL UP TO\nTHE WINDOW').evaluate().isEmpty;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));
      }
    });
    expect(find.text('PULL UP TO\nTHE WINDOW'), findsOneWidget);
    expect(find.text('WEAPON SHOP'), findsOneWidget);
    expect(find.text('BADGES'), findsOneWidget);
    expect(find.text('SETTINGS'), findsOneWidget);
  });
}

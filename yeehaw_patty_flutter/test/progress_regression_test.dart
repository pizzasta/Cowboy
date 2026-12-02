import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:yeehaw_patty/game/save_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<SaveManager> fresh() async {
    SharedPreferences.setMockInitialValues({});
    return SaveManager.load();
  }

  test('daily claim survives same day and resets on next day', () async {
    final save = await fresh();
    save.refreshDailyChallenge(DateTime(2026, 12, 31, 8));
    save.dailyChallengeClaimed = true;
    save.refreshDailyChallenge(DateTime(2026, 12, 31, 23, 59));
    expect(save.dailyChallengeClaimed, isTrue);
    save.refreshDailyChallenge(DateTime(2027, 1, 1));
    expect(save.dailyChallengeDate, '2027-01-01');
    expect(save.dailyChallengeClaimed, isFalse);
  });

  test('shift records never decrease or overwrite other shifts', () async {
    final save = await fresh();
    expect(save.recordShiftScore('day', 500), isTrue);
    expect(save.recordShiftScore('day', 500), isFalse);
    expect(save.recordShiftScore('day', 499), isFalse);
    expect(save.recordShiftScore('night', 200), isTrue);
    expect(save.recordShiftScore('day', 600), isTrue);
    expect(save.shiftHighScores, {'day': 600, 'night': 200});
  });

  test('modifier records remain separate from normal records', () async {
    final save = await fresh();
    save.recordShiftScore('night', 500);
    expect(save.recordModifierScore('blackFriday', 300), isTrue);
    expect(save.recordModifierScore('blackFriday', 100), isFalse);
    expect(save.recordModifierScore('budgetCuts', 200), isTrue);
    expect(save.modifierHighScores, {'blackFriday': 300, 'budgetCuts': 200});
    expect(save.shiftHighScores, {'night': 500});
  });

  test('discoveries and unlocks persist without duplicates', () async {
    final save = await fresh();
    expect(save.discover('event.linda'), isTrue);
    expect(save.discover('event.linda'), isFalse);
    save.unlockedOutfits = ['accounting', 'accounting'];
    save.equippedOutfit = 'accounting';
    save.unlockedEndings = ['justice', 'justice'];
    final reopened = await SaveManager.load();
    expect(reopened.handbookDiscoveries, ['event.linda']);
    expect(reopened.unlockedOutfits, ['accounting']);
    expect(reopened.equippedOutfit, 'accounting');
    expect(reopened.unlockedEndings, ['justice']);
  });

  test('malformed score maps are recoverable', () async {
    final save = await fresh();
    save.setString(SaveManager.kShiftScores, '{broken');
    expect(save.shiftHighScores, isEmpty);
    expect(save.recordShiftScore('day', 100), isTrue);
    expect(save.shiftHighScores, {'day': 100});
  });

  test(
    'reset removes progress but preserves unrelated data and settings',
    () async {
      final save = await fresh();
      save.setString('unrelated.preference', 'keep');
      save.greasyGold = 500;
      save.discover('event.linda');
      save.dailyChallengeClaimed = true;
      save.phoneJiggle = false;
      save.screenShakeScale = 0.25;
      await save.resetAllProgress();
      expect(save.greasyGold, 0);
      expect(save.handbookDiscoveries, isEmpty);
      expect(save.dailyChallengeClaimed, isFalse);
      expect(save.phoneJiggle, isFalse);
      expect(save.screenShakeScale, 0.25);
      expect(save.getString('unrelated.preference'), 'keep');
    },
  );
}

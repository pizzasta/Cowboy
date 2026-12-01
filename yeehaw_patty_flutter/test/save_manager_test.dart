import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/save_manager.dart';
import 'package:yeehaw_patty/game/targets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a brand-new save has safe defaults', () async {
    SharedPreferences.setMockInitialValues({});
    final save = await SaveManager.load();
    expect(save.hasSeenIntro, isFalse);
    expect(save.hasCompletedTutorial, isFalse);
    expect(save.hasUnlockedNightShift, isFalse);
    expect(save.completedRuns, 0);
    expect(save.greasyGold, 0);
    expect(save.unlockedEndings, isEmpty);
    expect(save.unlockedOutfits, isEmpty);
    expect(save.equippedOutfit, isNull);
    expect(save.handbookDiscoveries, isEmpty);
    expect(save.shiftHighScores, isEmpty);
    expect(save.banjoVolume, 0.6);
    expect(save.splatVolume, 1.0);
    expect(save.phoneJiggle, isTrue);
    expect(save.screenShakeScale, 1.0);
    expect(save.reducedFlashing, isFalse);
    expect(save.version, SaveManager.currentVersion);
  });

  test('old saves migrate without losing anything', () async {
    SharedPreferences.setMockInitialValues({
      'yp.hasSeenIntro': true,
      'yp.hasUnlockedNightShift': true,
      'yp.greasyGold': 420,
      'yp.highScore': 9001,
      'yp.unlockedHats': ['paperCrown'],
      'yp.badges': ['catPetter'],
      'yp.runsCompleted': '7', // stored as the wrong type by a buggy build
    });
    final save = await SaveManager.load();
    expect(save.hasSeenIntro, isTrue);
    expect(save.greasyGold, 420);
    expect(save.completedRuns, 7);
    expect(save.prefs.get('yp.runsCompleted'), 7); // normalized to an int
    expect(save.unlockedHats, ['paperCrown']);
    expect(save.unlockedAchievements, ['catPetter']);
    expect(save.unlockedEndings, contains('justice'));
    expect(save.shiftHighScores['day'], 9001);
  });

  test('corrupted values fall back instead of crashing', () async {
    SharedPreferences.setMockInitialValues({
      'yp.saveVersion': SaveManager.currentVersion,
      'yp.shiftHighScores': '{not json',
      'yp.musicVolume': 'loud',
      'yp.greasyGold': true,
    });
    final save = await SaveManager.load();
    expect(save.shiftHighScores, isEmpty);
    expect(save.banjoVolume, 0.6);
    expect(save.greasyGold, 0);
  });

  test('shift scores, handbook and daily challenge round-trip', () async {
    SharedPreferences.setMockInitialValues({});
    final save = await SaveManager.load();
    expect(save.recordShiftScore('night', 500), isTrue);
    expect(save.recordShiftScore('night', 200), isFalse);
    expect(save.shiftHighScores, {'night': 500});
    expect(save.discover('target.sliderBox'), isTrue);
    expect(save.discover('target.sliderBox'), isFalse);
    save.refreshDailyChallenge(DateTime(2026, 12, 1));
    save.dailyChallengeClaimed = true;
    save.refreshDailyChallenge(DateTime(2026, 12, 1, 23));
    expect(save.dailyChallengeClaimed, isTrue);
    save.refreshDailyChallenge(DateTime(2026, 12, 2));
    expect(save.dailyChallengeDate, '2026-12-02');
    expect(save.dailyChallengeClaimed, isFalse);
  });

  test('Reset All Progress wipes progress but keeps settings', () async {
    SharedPreferences.setMockInitialValues({
      'yp.greasyGold': 999,
      'yp.hasUnlockedNightShift': true,
      'yp.endingsSeen': ['flawless'],
      'yp.alvieCrowned': true,
      'yp.musicVolume': 0.2,
      'yp.noShakeMode': true,
    });
    final data = await GameData.load();
    await data.resetAllProgress();
    expect(data.greasyGold, 0);
    expect(data.hasUnlockedNightShift, isFalse);
    expect(data.endingsSeen, isEmpty);
    expect(data.alvieCrowned, isFalse);
    expect(data.musicVolume, 0.2);
    expect(data.noShakeMode, isTrue);
  });

  test('target art hooks fall back gracefully', () {
    final foil = TargetSprites.of(TargetKind.doubleBacon);
    expect(foil.assetFor(TargetLook.normal), 'burger_foil');
    expect(foil.assetFor(TargetLook.damaged), 'burger_foil_damaged');
    expect(foil.assetFor(TargetLook.defeated), 'burger_foil_defeated');
    final box = TargetSprites.of(TargetKind.sliderBox);
    expect(box.assetFor(TargetLook.defeated), 'slider_box');
    expect(TargetKind.miniSlider.isBurger, isTrue);
    expect(TargetKind.salad.isBurger, isFalse);
  });
}

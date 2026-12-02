import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:yeehaw_patty/game/save_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('invalid numeric settings and negative progress are safe', () async {
    SharedPreferences.setMockInitialValues({
      SaveManager.kMusic: 'NaN',
      SaveManager.kSfx: 'Infinity',
      SaveManager.kGold: -5,
      SaveManager.kRuns: -1,
    });
    final save = SaveManager(await SharedPreferences.getInstance());
    expect(save.banjoVolume, 0.6);
    expect(save.splatVolume, 1.0);
    expect(save.greasyGold, 0);
    expect(save.completedRuns, 0);
  });
  test('migration preserves existing discoveries and unlocks', () async {
    SharedPreferences.setMockInitialValues({
      SaveManager.kGold: 420,
      SaveManager.kNightShift: true,
      SaveManager.kHighScore: 900,
      SaveManager.kHandbook: ['event.linda'],
      SaveManager.kOutfits: ['accounting'],
    });
    final save = await SaveManager.load();
    expect(save.greasyGold, 420);
    expect(save.unlockedEndings, contains('justice'));
    expect(save.handbookDiscoveries, contains('event.linda'));
    expect(save.unlockedOutfits, contains('accounting'));
    expect(save.shiftHighScores['day'], 900);
    await save.migrate();
    expect(save.greasyGold, 420);
  });
  test('reset preserves accessibility and sound preferences', () async {
    SharedPreferences.setMockInitialValues({
      SaveManager.kGold: 100,
      SaveManager.kReducedFlashing: true,
      SaveManager.kNoShake: true,
      SaveManager.kMusic: 0.2,
    });
    final save = await SaveManager.load();
    await save.resetAllProgress();
    expect(save.greasyGold, 0);
    expect(save.reducedFlashing, true);
    expect(save.noShakeMode, true);
    expect(save.banjoVolume, 0.2);
  });
}

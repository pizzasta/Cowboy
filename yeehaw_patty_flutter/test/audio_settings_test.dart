// Independent music / sound / voice / haptics settings, and how the game's
// audio behaves next to the rest of the phone.
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('music, sound, voice and haptics are separate and saved', () async {
    SharedPreferences.setMockInitialValues({});
    final data = await GameData.load();
    expect(data.voiceVolume, 1, reason: 'voices on by default');
    data.musicVolume = 0.1;
    data.sfxVolume = 0.4;
    data.voiceVolume = 0;
    data.haptics = false;
    final again = await GameData.load();
    expect(again.musicVolume, closeTo(0.1, 1e-9));
    expect(again.sfxVolume, closeTo(0.4, 1e-9));
    expect(again.voiceVolume, 0);
    expect(again.haptics, isFalse);
  });

  test('Alvie has male voice slots, silent until recorded', () {
    final alvie = Sfx.values.where((s) => s.file.startsWith('vo_alvie_'));
    expect(alvie.length, greaterThanOrEqualTo(6));
  });

  test('game audio respects the silent switch and mixes with music', () {
    expect(gameAudioContext.iOS.category, AVAudioSessionCategory.ambient);
    expect(gameAudioContext.android.audioFocus, AndroidAudioFocus.none);
    expect(gameAudioContext.android.usageType, AndroidUsageType.game);
  });

  testWidgets('reduced motion and flashing follow the phone until chosen', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    SharedPreferences.setMockInitialValues({});
    final data = await GameData.load();
    expect(data.reducedMotion, isTrue);
    expect(data.reducedFlashing, isTrue);
    data.reducedMotion = false; // the player's choice wins from now on
    data.reducedFlashing = false;
    final again = await GameData.load();
    expect(again.reducedMotion, isFalse);
    expect(again.reducedFlashing, isFalse);
  });
}

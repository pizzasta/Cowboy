import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/motion.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<GameData> fresh([Map<String, Object> prefs = const {}]) async {
    SharedPreferences.setMockInitialValues(prefs);
    return GameData.load();
  }

  tearDown(() => MotionPrefs.reduced = false);

  group('Endings', () {
    test('all four endings are reachable from the rules', () {
      // Justice: the normal Wave 10 clear (no secret applies).
      expect(
        YeehawGame.secretEndingFor(
          lostALife: true,
          saladsShot: 2,
          alviePets: 0,
        ),
        isNull,
      );
      expect(
        YeehawGame.secretEndingFor(
          lostALife: false,
          saladsShot: 0,
          alviePets: 0,
        ),
        Ending.flawless,
      );
      expect(
        YeehawGame.secretEndingFor(
          lostALife: true,
          saladsShot: 0,
          alviePets: 10,
        ),
        Ending.alvie,
      );
      // Healthy Choices is its own path (enough salads), never a Wave 10 one.
      expect(Ending.values, hasLength(4));
      expect(Ending.healthy.title, 'Healthy Choices');
    });

    test('every ending is remembered once, across a reload', () async {
      final data = await fresh();
      for (final e in Ending.values) {
        data.markEndingSeen(e.name);
        data.markEndingSeen(e.name); // duplicates are ignored
      }
      expect(data.endingsSeen, hasLength(4));
      final again = await GameData.load();
      expect(again.endingsSeen, containsAll(Ending.values.map((e) => e.name)));
    });
  });

  group('Night Shift', () {
    test('unlocks once, persists, and unlocks its outfit', () async {
      final data = await fresh();
      expect(data.hasUnlockedNightShift, isFalse);
      expect(data.outfitEarned(Outfit.nightShiftDeputy), isFalse);
      data.unlockNightShift();
      final again = await GameData.load();
      expect(again.hasUnlockedNightShift, isTrue);
      expect(again.outfitEarned(Outfit.nightShiftDeputy), isTrue);
    });
  });

  group('First shift', () {
    test('run one is the small one; everything arrives after it', () async {
      final data = await fresh();
      expect(data.firstShiftDone, isFalse);
      data.completeRun();
      expect(data.firstShiftDone, isTrue);
      final again = await GameData.load();
      expect(again.firstShiftDone, isTrue);
    });

    test('existing players never see the first shift again', () async {
      final data = await fresh({'yp.runsCompleted': 12});
      expect(data.firstShiftDone, isTrue);
    });
  });

  group('Accessibility', () {
    test('Reduced Motion persists and drives the motion scale', () async {
      final data = await fresh();
      expect(data.reducedMotion, isFalse);
      expect(MotionPrefs.scale, 1);
      data.reducedMotion = true;
      expect(MotionPrefs.scale, lessThan(0.5));
      MotionPrefs.reduced = false; // a fresh launch reads it from the save
      final again = await GameData.load();
      expect(again.reducedMotion, isTrue);
      expect(MotionPrefs.reduced, isTrue);
    });

    test('accessibility settings survive Reset All Progress', () async {
      final data = await fresh();
      data
        ..reducedMotion = true
        ..reducedFlashing = true
        ..screenShakeScale = 0.25;
      data.completeRun();
      await data.resetAllProgress();
      final again = await GameData.load();
      expect(again.reducedMotion, isTrue);
      expect(again.reducedFlashing, isTrue);
      expect(again.screenShakeScale, closeTo(0.25, 1e-9));
    });
  });
}

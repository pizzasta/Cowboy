import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/motion.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/tuning.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<GameData> fresh([Map<String, Object> prefs = const {}]) async {
    SharedPreferences.setMockInitialValues(prefs);
    return GameData.load();
  }

  tearDown(() => MotionPrefs.reduced = false);

  group('Endings', () {
    test('all six endings are reachable from the rules', () {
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
      // Wave 25 is the twist (Linda Was Corporate); Wave 30, aboard the
      // Mothership, is the story's real ending.
      expect(Ending.values, hasLength(6));
      expect(Ending.healthy.title, 'Healthy Choices');
      expect(Ending.corporate.title, 'Linda Was Corporate');
      expect(Ending.mothership.title, 'The Final Pickle');
    });

    test('every ending is remembered once, across a reload', () async {
      final data = await fresh();
      for (final e in Ending.values) {
        data.markEndingSeen(e.name);
        data.markEndingSeen(e.name); // duplicates are ignored
      }
      expect(data.endingsSeen, hasLength(6));
      final again = await GameData.load();
      expect(again.endingsSeen, containsAll(Ending.values.map((e) => e.name)));
    });
  });

  group('Healthy Choices, through gameplay', () {
    testWidgets('three salads shot in one run trigger the traitor ending', (
      tester,
    ) async {
      SoundManager.enabled = false;
      SharedPreferences.setMockInitialValues({
        'yp.hasSeenIntro': true,
        'yp.hasCompletedTutorial': true,
        'yp.runsCompleted': 3, // not the first shift
      });
      late YeehawGame game;
      await tester.runAsync(() async {
        game = YeehawGame(data: await GameData.load());
        for (final name in const [
          YeehawGame.ovIntro,
          YeehawGame.ovTitle,
          YeehawGame.ovPause,
          YeehawGame.ovGamble,
          YeehawGame.ovReceipt,
          YeehawGame.ovVictory,
          YeehawGame.ovShop,
          YeehawGame.ovSettings,
          YeehawGame.ovBadges,
          YeehawGame.ovStats,
          YeehawGame.ovRate,
        ]) {
          game.overlays.addEntry(name, (_, _) => const SizedBox());
        }
        final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
        await game.art.load(game.images, manifest.listAssets());
      });
      game.onGameResize(Vector2(390, 844));
      game.startRun();
      expect(game.state, GameState.playing);
      expect(Tuning.healthyEndingSalads, 3);

      for (var i = 0; i < Tuning.healthyEndingSalads; i++) {
        // Let the gun cool down between shots (updates are clamped to
        // 1/20 s, so step through real frames).
        for (var f = 0; f < 30; f++) {
          game.update(1 / 20);
        }
        // Clear whatever the wave spawned meanwhile: a burger that drifts
        // over the salad would (correctly) win the tap and hide the rule.
        game.targets.clear();
        final at = game.debugPlaceSalad();
        game.pointerDown(at, pointer: 1);
        game.pointerUp(at, pointer: 1);
        expect(game.saladsShot, i + 1, reason: 'salad ${i + 1} was shot');
      }

      // A short lead-in (the road clears, Patty and Alvie have a word),
      // then the ending screen.
      expect(game.ending, Ending.healthy);
      expect(game.inOutro, isTrue);
      for (
        var t = 0.0;
        t < 15 && game.state != GameState.victory;
        t += 1 / 20
      ) {
        game.update(1 / 20);
      }
      expect(game.traitor, isTrue);
      expect(game.state, GameState.victory);
      expect(game.data.endingsSeen, contains(Ending.healthy.name));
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

// The UFO in normal play: a brand-new player's first Wave 1 always gets
// the abduction and the tiny alien parade (last one trips), in a quiet
// moment, before the wave ends, on every difficulty. Played the way a
// person plays (the realistic-player bot, normal start), not the demo.
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/alien_scenes.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/story_director.dart';
import 'package:yeehaw_patty/game/tuning.dart';
import 'package:yeehaw_patty/game/tiny_aliens.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// A brand-new player who has just finished the tutorial.
  Future<YeehawGame> newPlayer(WidgetTester tester, Difficulty d) async {
    SoundManager.enabled = false;
    SharedPreferences.setMockInitialValues({
      'yp.hasSeenIntro': true,
      'yp.hasCompletedTutorial': true,
    });
    late YeehawGame g;
    await tester.runAsync(() async {
      g = YeehawGame(data: await GameData.load());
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
        g.overlays.addEntry(name, (_, _) => const SizedBox());
      }
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      await g.art.load(g.images, manifest.listAssets());
    });
    g.data.difficulty = d;
    g.onGameResize(Vector2(390, 844));
    g.debugBot('human');
    return g;
  }

  for (final d in Difficulty.values) {
    testWidgets('${d.label}: the first shift\'s Wave 1 always has the UFO, '
        'the whole abduction and the parade', (tester) async {
      for (var player = 0; player < 4; player++) {
        final g = await newPlayer(tester, d);
        expect(g.data.firstShiftDone, isFalse);
        g.startRun();
        double? ufoAt, upAt, burgerAfter;
        var paradeDone = false, tripped = false, maxBurgers = 0;
        var maxFocus = 0.0;
        for (var t = 0.0; t < 120 && g.wave == 1 && g.inRun; t += 1 / 30) {
          final before = g.targets.length;
          g.update(1 / 30);
          if (g.storyFocus > maxFocus) maxFocus = g.storyFocus;
          final winding = g.debugStoryStage == StoryStage.resolve;
          if (winding) upAt ??= g.waveClock;
          if (upAt != null &&
              burgerAfter == null &&
              g.targets.length > before) {
            burgerAfter = g.waveClock - upAt;
          }
          // The road is quiet while the joke plays; once the aliens are on
          // their feet and walking off, the line picks back up.
          if (g.lindaShow && !winding) {
            ufoAt ??= g.waveClock;
            final burgers = g.targets
                .where((x) => !x.dead && x.kind.isBurger)
                .length;
            if (burgers > maxBurgers) maxBurgers = burgers;
          }
          final p = g.aliens;
          if (p != null && p.aliens.any((a) => a.pose == AlienPose.tripped)) {
            tripped = true;
          }
          if (ufoAt != null && p == null && !g.lindaShow) paradeDone = true;
        }
        expect(ufoAt, isNotNull, reason: 'player $player: the UFO came');
        expect(paradeDone, isTrue, reason: 'and the parade finished in Wave 1');
        expect(tripped, isTrue, reason: 'the last alien tripped');
        expect(maxBurgers, lessThanOrEqualTo(2), reason: 'a quiet road');
        expect(maxFocus, greaterThan(0.9), reason: '"watch this" lean-in');
        expect(g.storyFocus, lessThan(0.05), reason: 'and back out after');
        expect(upAt, isNotNull, reason: 'the line resumed as they walked');
        expect(
          burgerAfter,
          lessThanOrEqualTo(Tuning.storyResumeGap / 0.9 + 0.2),
          reason: 'the next burger comes within about 2.5 seconds',
        );
        expect(g.aliensKnown, isTrue);
      }
    });
  }

  testWidgets('a first shift lost before the UFO owes it to the next', (
    tester,
  ) async {
    final g = await newPlayer(tester, Difficulty.classic);
    g.startRun();
    // Gone in the first few seconds, before Linda has said her piece.
    for (var t = 0.0; t < 3; t += 1 / 30) {
      g.update(1 / 30);
    }
    expect(g.lindaShow, isFalse);
    expect(g.aliensKnown, isFalse);
    g.startRun();
    var seen = false;
    for (var t = 0.0; t < 90 && g.wave == 1 && !seen; t += 1 / 30) {
      g.update(1 / 30);
      seen = g.lindaShow;
    }
    expect(seen, isTrue);
  });

  testWidgets('afterwards: the UFO comes back in every Wave 1, and the alien '
      'scenes follow in the same shift', (tester) async {
    final g = await newPlayer(tester, Difficulty.casual);
    var encores = 0;
    final scenes = <AlienSceneKind>{};
    for (var run = 0; run < 7; run++) {
      g.startRun();
      var ufo = false;
      final last = run == 0 ? 9 : 1; // encores only ever come in Wave 1
      for (var t = 0.0; t < 900 && g.inRun && g.wave <= last; t += 1 / 30) {
        if (g.state == GameState.gamble) g.answerSupersize(false);
        g.update(1 / 30);
        if (g.lindaShow) {
          expect(g.wave, 1);
          ufo = true;
        }
        if (run == 0 && g.alienScene != null) scenes.add(g.alienScene!.kind);
      }
      if (run == 0) {
        expect(ufo, isTrue);
        expect(scenes, contains(AlienSceneKind.gasPump), reason: 'run one');
      } else if (ufo) {
        encores++;
      }
    }
    expect(encores, 6, reason: 'every shift after the first, too');
  });

  testWidgets('a tutorial burger that reaches Patty starts over without '
      'crashing', (tester) async {
    final g = await newPlayer(tester, Difficulty.classic);
    g.data.markTutorialComplete();
    SharedPreferences.setMockInitialValues({'yp.hasSeenIntro': true});
    late YeehawGame fresh;
    await tester.runAsync(() async {
      fresh = YeehawGame(data: await GameData.load());
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      await fresh.art.load(fresh.images, manifest.listAssets());
    });
    fresh.onGameResize(Vector2(390, 844));
    fresh.startRun();
    expect(fresh.state, GameState.tutorial);
    // Nobody taps: the burger walks all the way in, twice.
    for (var t = 0.0; t < 20; t += 1 / 30) {
      fresh.update(1 / 30);
    }
    expect(fresh.state, GameState.tutorial);
    expect(fresh.tutorialStep, 1);
    expect(fresh.targets.where((x) => !x.dead), isNotEmpty);
  });

  testWidgets('playtest scene links never tell the story for the normal '
      'game', (tester) async {
    for (final demo in const ['aliens_gas', 'aliens_fair', 'play9']) {
      final g = await newPlayer(tester, Difficulty.classic);
      g.debugRunDemo(demo);
      expect(g.aliensKnown, isTrue, reason: '$demo plays as if they landed');
      expect(
        g.data.save.handbookDiscoveries,
        isNot(contains(YeehawGame.aliensEntry)),
        reason: '$demo must not write it to the real save',
      );
    }
  });
}

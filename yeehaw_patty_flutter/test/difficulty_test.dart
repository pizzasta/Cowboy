// Casual, Classic and Outlaw (Settings > Difficulty), and the late-game
// calm: one special event at a time, a capped crowd, a hat back after each
// boss, and text that never hides a target. Balance numbers come from the
// realistic-player bot (docs/DIFFICULTY.md); these tests pin the rules.

import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/alien_scenes.dart';
import 'package:yeehaw_patty/game/components/effects.dart';
import 'package:yeehaw_patty/game/components/target.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/tuning.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<YeehawGame> game(
    WidgetTester tester, {
    Difficulty difficulty = Difficulty.classic,
    bool aliensKnown = false,
    bool start = true,
  }) async {
    SoundManager.enabled = false;
    SharedPreferences.setMockInitialValues({
      'yp.hasSeenIntro': true,
      'yp.hasCompletedTutorial': true,
      'yp.runsCompleted': 5,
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
    if (aliensKnown) g.data.save.discover(YeehawGame.aliensEntry);
    g.data.difficulty = difficulty;
    g.onGameResize(Vector2(390, 844));
    if (start) g.startRun();
    return g;
  }

  testWidgets('the choice is saved, kept through a progress reset, and '
      'locked in when a shift starts', (tester) async {
    final g = await game(tester, difficulty: Difficulty.casual);
    expect(g.difficulty, Difficulty.casual);
    expect(g.lives, Tuning.startingLives + 2, reason: 'Casual: five hats');
    g.data.difficulty = Difficulty.outlaw;
    expect(g.difficulty, Difficulty.casual, reason: 'not mid-shift');
    await tester.runAsync(() => g.data.resetAllProgress());
    expect(g.data.difficulty, Difficulty.outlaw, reason: 'a setting survives');
    g.startRun();
    expect(g.difficulty, Difficulty.outlaw);
    expect(g.lives, Tuning.startingLives);
    expect(Difficulty.fromId('nonsense'), Difficulty.classic);
  });

  testWidgets('Casual is fewer, slower and bigger; Outlaw is never faster', (
    tester,
  ) async {
    final speeds = <Difficulty, double>{};
    final gaps = <Difficulty, double>{};
    final widths = <Difficulty, double>{};
    for (final d in Difficulty.values) {
      final g = await game(tester, difficulty: d);
      g.debugStartAtWave(8);
      speeds[d] = g.debugSpeed;
      gaps[d] = g.debugSpawnInterval;
      // Wave 8's mix is random: allow time for a plain burger to show up.
      for (var t = 0.0; t < 90 && widths[d] == null; t += 1 / 30) {
        g.lives = 3;
        g.update(1 / 30);
        for (final x in g.targets) {
          // The After-Hours glow burger is drawn 10% bigger on purpose
          // (its glow is part of the sprite): compare plain ones only.
          if (x.kind == TargetKind.classic &&
              !x.dead &&
              x.asset == 'burger_classic') {
            widths[d] = x.baseWidth;
          }
        }
      }
    }
    expect(speeds[Difficulty.casual]!, lessThan(speeds[Difficulty.classic]!));
    expect(speeds[Difficulty.outlaw], speeds[Difficulty.classic]);
    expect(gaps[Difficulty.casual]!, greaterThan(gaps[Difficulty.classic]!));
    expect(
      widths[Difficulty.casual]!,
      greaterThan(widths[Difficulty.classic]! * 1.1),
    );
    expect(widths[Difficulty.outlaw], widths[Difficulty.classic]);
  });

  testWidgets('winning a boss fight gives a hat back on Casual and Classic, '
      'not on Outlaw', (tester) async {
    for (final d in Difficulty.values) {
      final g = await game(tester, difficulty: d);
      g.debugStartAtWave(3);
      g.lives = g.maxLives - 1;
      for (var t = 0.0; t < 90 && g.wave == 3; t += 1 / 30) {
        g.targets.removeWhere((x) => !identical(x, g.boss));
        g.debugDefeatBoss(); // the fight is won
        if (g.state == GameState.gamble) g.answerSupersize(false);
        g.update(1 / 30);
      }
      expect(g.wave, 4, reason: d.label);
      expect(
        g.lives,
        d.bossRefill ? g.maxLives : g.maxLives - 1,
        reason: d.label,
      );
      expect(g.hatsRefilled, d.bossRefill ? 1 : 0);
      expect(g.lostALife, isFalse);
    }
    await tester.pump(const Duration(seconds: 1)); // the kill-cam's capture
  });

  testWidgets('a boss that walks into Patty gives no hat back', (tester) async {
    final g = await game(tester);
    g.debugStartAtWave(3);
    for (var t = 0.0; t < 120 && g.wave == 3; t += 1 / 30) {
      g.targets.removeWhere((x) => !identical(x, g.boss));
      if (g.lives < 2) g.lives = 2; // survive the hit
      if (g.state == GameState.gamble) g.answerSupersize(false);
      g.update(1 / 30);
    }
    expect(g.wave, 4);
    expect(g.hatsRefilled, 0);
  });

  testWidgets('Casual\'s extra hats also apply to a shift that starts with '
      'the tutorial', (tester) async {
    SharedPreferences.setMockInitialValues({'yp.hasSeenIntro': true});
    late YeehawGame g;
    await tester.runAsync(() async {
      g = YeehawGame(data: await GameData.load());
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      await g.art.load(g.images, manifest.listAssets());
    });
    g.data.difficulty = Difficulty.casual;
    g.onGameResize(Vector2(390, 844));
    g.startRun();
    expect(g.state, GameState.tutorial);
    g.debugFinishTutorial();
    expect(g.state, GameState.playing);
    expect(g.maxLives, Tuning.startingLives + 2);
    expect(g.lives, g.maxLives);
  });

  testWidgets('late waves: one special event at a time, and a capped crowd', (
    tester,
  ) async {
    final g = await game(tester, aliensKnown: true);
    g.debugBot('human');
    var overlaps = 0, frames = 0, overCap = 0;
    final seen = <String>{};
    // At least three runs; more (up to eight) until both kinds of event
    // have shown up. With the ice cream machine retired, a hazard is mostly
    // a clog, and the bot rarely fires hard enough for one: each wave it
    // keeps the gun hot (a trigger-happy player) until it has had one,
    // and the game still decides whether a clog may land now.
    for (
      var run = 0;
      run < 3 || (run < 8 && !seen.containsAll(['hazard', 'special']));
      run++
    ) {
      g.startRun();
      g.debugStartAtWave(4);
      var cloggedWave = 0;
      for (var t = 0.0; t < 400 && g.wave <= 10; t += 1 / 30) {
        g.lives = 3; // keep going: this is about the late waves
        if (g.debugEventsActive.contains('hazard')) cloggedWave = g.wave;
        if (cloggedWave != g.wave && g.waveClock > 8) {
          g.heat = math.max(g.heat, 0.99);
        }
        if (g.state == GameState.gamble) g.answerSupersize(false);
        g.update(1 / 30);
        final now = g.debugEventsActive;
        seen.addAll(now);
        frames++;
        if (now.length > 1) overlaps++;
        final live = g.targets
            .where((x) => !x.dead && x.kind != TargetKind.debris)
            .length;
        // A slider box opens into three: allow that burst over the cap.
        if (g.wavePart == WavePart.regular &&
            !g.isFever &&
            live > g.debugTargetCap + 3) {
          overCap++;
        }
      }
    }
    expect(frames, greaterThan(10000));
    expect(seen, containsAll(['hazard', 'special']), reason: 'events happen');
    expect(overlaps, 0, reason: 'never two special events at once');
    expect(overCap, 0);
  });

  testWidgets('every alien scene still plays on Casual', (tester) async {
    final g = await game(
      tester,
      difficulty: Difficulty.casual,
      aliensKnown: true,
    );
    g.debugStartAtWave(4);
    final scenes = <AlienSceneKind>{};
    for (var t = 0.0; t < 600 && g.wave <= 9; t += 1 / 30) {
      g.lives = g.maxLives;
      g.machine = null;
      g.ranchGlobs.clear();
      // Nobody plays here: clear the road the way a player would.
      for (final x in g.targets) {
        if (!identical(x, g.boss) && x.kind.isBurger) x.kill();
      }
      g.boss?.hp = 0;
      if (g.state == GameState.gamble) g.answerSupersize(false);
      g.update(1 / 30);
      final s = g.alienScene;
      if (s != null) scenes.add(s.kind);
    }
    expect(
      scenes,
      containsAll([
        AlienSceneKind.gasPump,
        AlienSceneKind.judging,
        AlienSceneKind.glowParty,
      ]),
    );
  });

  testWidgets('a banner or speech bubble never hides a live target', (
    tester,
  ) async {
    final g = await game(tester);
    g.debugStartAtWave(4);
    for (var t = 0.0; t < 20; t += 1 / 30) {
      g.lives = 3;
      g.update(1 / 30);
      if (g.targets.any((x) => !x.dead && x.kind == TargetKind.classic)) break;
    }
    final burger = g.targets.firstWhere(
      (x) => !x.dead && x.kind == TargetKind.classic,
    );
    final over = Rect.fromCenter(
      center: Offset(burger.x, burger.y),
      width: 200,
      height: 60,
    );
    expect(g.debugSeeThrough(over), Tuning.textOverTarget);
    expect(g.debugSeeThrough(const Rect.fromLTWH(0, -200, 10, 10)), 1);
    // The banner reports the area it covers, band or not.
    final b = GameBanner('WAVE 9', subtitle: 'AFTER HOURS');
    final area = b.area(const Size(390, 844));
    expect(area.center.dy, closeTo(844 * 0.4 + 12, 1));
    expect(area.width, greaterThan(300));
  });
}

// Aggressive QA: chaos input, lifecycle churn, long sessions and extreme
// saves, run headless against the real game rules and art.
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SizedBox, AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/tuning.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';
import 'package:yeehaw_patty/ui/victory_ending_overlay.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<YeehawGame> boot(
    WidgetTester tester, {
    Map<String, Object> prefs = const {},
    Vector2? screen,
  }) async {
    SoundManager.enabled = false;
    SharedPreferences.setMockInitialValues({
      'yp.hasSeenIntro': true,
      'yp.hasCompletedTutorial': true,
      'yp.runsCompleted': 3,
      ...prefs,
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
    game.onGameResize(screen ?? Vector2(390, 844));
    return game;
  }

  /// Largest size each effect list reached, for leak checks.
  final peaks = <String, int>{};
  void sample(YeehawGame g) {
    void peak(String k, int n) => peaks[k] = math.max(peaks[k] ?? 0, n);
    peak('targets', g.targets.length);
    peak('debris', g.debris.length);
    peak('splats', g.splats.length);
    peak('stains', g.stains.length);
    peak('popups', g.popups.length);
    peak('tracers', g.tracers.length);
    peak('flashes', g.flashes.length);
    peak('banners', g.banners.length);
    peak('ranchGlobs', g.ranchGlobs.length);
    peak('smudges', g.smudges.length);
    peak('dust', g.dust.length);
    peak('scraps', g.scraps.length);
    peak('hatFlights', g.hatFlights.length);
  }

  void expectBounded() {
    // Caps the game promises (see AUDIT_REPORT §1), plus sane ceilings for
    // the rest: none of these may grow with session length.
    expect(peaks['debris']!, lessThanOrEqualTo(200));
    expect(peaks['stains']!, lessThanOrEqualTo(30));
    expect(peaks['splats']!, lessThanOrEqualTo(64));
    for (final k in peaks.keys) {
      expect(peaks[k]!, lessThan(400), reason: '$k grew to ${peaks[k]}');
    }
  }

  void expectFinite(YeehawGame g) {
    for (final t in g.targets) {
      expect(t.x.isFinite && t.y.isFinite, isTrue, reason: '${t.kind}');
    }
    expect(g.score, greaterThanOrEqualTo(0));
    expect(g.lives, greaterThanOrEqualTo(0));
  }

  testWidgets('chaos: 5-finger mashing, pause, background and restart spam', (
    tester,
  ) async {
    peaks.clear();
    final g = await boot(tester);
    final rng = math.Random(7);
    g.startRun();
    const dts = [1 / 30, 1 / 60, 1 / 120, 0.25, 0.0];
    for (var i = 0; i < 12000; i++) {
      final roll = rng.nextDouble();
      // Taps anywhere, including off-screen and on the HUD.
      final p = Offset(
        rng.nextDouble() * 500 - 55,
        rng.nextDouble() * 950 - 50,
      );
      final finger = rng.nextInt(5);
      if (roll < 0.30) {
        g.pointerDown(p, pointer: finger);
      } else if (roll < 0.55) {
        g.pointerUp(p, pointer: finger);
      } else if (roll < 0.57) {
        g.pointerCancel(pointer: finger);
      } else if (roll < 0.58) {
        g.pause();
      } else if (roll < 0.59) {
        g.resume();
      } else if (roll < 0.595) {
        g.appLifecycleChanged(AppLifecycleState.paused);
        g.appLifecycleChanged(AppLifecycleState.resumed);
        g.resume();
      } else if (roll < 0.598) {
        g.startRun(); // RIDE AGAIN mid-run
      } else if (roll < 0.6) {
        g.quitToMenu();
        g.startRun();
      }
      if (g.state == GameState.gameOver && rng.nextBool()) g.startRun();
      g.lives = math.max(g.lives, 1);
      g.update(dts[rng.nextInt(dts.length)]);
      sample(g);
      if (i % 500 == 0) expectFinite(g);
    }
    expectBounded();
  });

  testWidgets('repeated deaths with instant restarts leave no residue', (
    tester,
  ) async {
    final g = await boot(tester);
    for (var r = 0; r < 25; r++) {
      g.startRun();
      // Hands off: burgers walk through until the last hat goes.
      for (var i = 0; i < 30 * 400 && g.state != GameState.gameOver; i++) {
        g.update(1 / 30);
      }
      expect(g.state, GameState.gameOver, reason: 'run $r did not end');
    }
    g.startRun();
    expect(g.score, 0);
    expect(g.wave, lessThanOrEqualTo(1));
    expect(g.aimSaves, 0);
    expect(g.goldEarned, 0);
  });

  for (final fps in [30, 60, 120]) {
    testWidgets('long Night Shift session at $fps FPS stays bounded', (
      tester,
    ) async {
      peaks.clear();
      final g = await boot(tester);
      g.data.unlockNightShift();
      g.debugBot('skilled');
      g.startRun();
      g.debugStartAtWave(11);
      final dt = 1 / fps;
      final seen = <String>{};
      var maxWave = 0;
      // 12 minutes of play; the bot never runs out of hats.
      for (var t = 0.0; t < 720; t += dt) {
        if (g.state == GameState.gameOver) break;
        g.lives = math.max(g.lives, 2);
        g.update(dt);
        sample(g);
        for (final b in g.banners) {
          seen.add(b.title);
        }
        maxWave = math.max(maxWave, g.wave);
      }
      expectFinite(g);
      expectBounded();
      expect(maxWave, greaterThan(13), reason: 'Night Shift stalled');
      // ignore: avoid_print
      print(
        '$fps FPS: reached wave $maxWave, peaks $peaks, '
        '${seen.length} distinct banners',
      );
    });
  }

  testWidgets('full campaign at 60 FPS: bosses, victory, no crash', (
    tester,
  ) async {
    peaks.clear();
    final g = await boot(tester);
    g.debugBot('skilled');
    g.startRun();
    var bossSeen = false;
    var reachedVictory = false;
    for (var t = 0.0; t < 1200; t += 1 / 60) {
      // Enough hats that two hits in one frame can't end the campaign.
      g.lives = math.max(g.lives, 6);
      g.update(1 / 60);
      sample(g);
      if (g.boss != null) bossSeen = true;
      // The test harness skips the ending cutscene and goes straight on
      // into Night Shift in the same frame, recording the clear.
      if (g.state == GameState.victory || g.debugClears.isNotEmpty) {
        reachedVictory = true;
        break;
      }
    }
    expect(bossSeen, isTrue);
    expect(
      reachedVictory,
      isTrue,
      reason: 'ended in ${g.state.name} on wave ${g.wave}',
    );
    expectBounded();
  });

  testWidgets('extreme gold, score and stats survive load, buy and a run', (
    tester,
  ) async {
    const huge = 9007199254740991; // largest exact int on the web
    final g = await boot(
      tester,
      prefs: {
        'yp.greasyGold': huge,
        'yp.highScore': huge,
        'yp.stat.burgersBlasted': huge,
      },
    );
    // Saves clamp currency to a 32-bit range so it can never overflow.
    expect(g.data.greasyGold, 2147483647);
    for (final w in Weapon.values) {
      if (w.earnedBy != null) {
        // Earned in the story, never sold: no amount of gold buys it.
        expect(g.data.purchase(w), isFalse);
        g.data.clearChapter(w.earnedBy!);
      }
      expect(g.data.purchase(w), isTrue);
      g.data.equip(w);
      expect(g.data.equipped, w);
    }
    expect(g.data.greasyGold, greaterThan(0));
    expect(g.data.employeeRank, 'LEGENDARY OUTLAW');
    expect(g.data.nextGoal(), isNot(contains('-')));
    g.startRun();
    for (var i = 0; i < 300; i++) {
      g.update(1 / 30);
    }
    expectFinite(g);
  });

  testWidgets('garbage in every save key never crashes boot or a run', (
    tester,
  ) async {
    final g = await boot(
      tester,
      prefs: {
        'yp.greasyGold': -500,
        'yp.highScore': -1,
        'yp.equippedWeapon': 'laserCannon',
        'yp.unlockedWeapons': ['bazooka', 'mustardRepeater'],
        'yp.highestWave': 'eleventy', // wrong type entirely
        'yp.modifierHighScores': '{not json',
        'yp.shiftHighScores': '][',
        'yp.handbookDiscoveries': 42,
        'yp.equippedOutfit': 'nonexistent',
        'yp.unlockedOutfits': ['?', ''],
        'yp.activeModifiers': ['notAModifier', 'understaffed'],
        'yp.dailyKind': 999,
        'yp.dailyGoal': -3,
        'yp.musicVolume': 7.5,
        'yp.screenShakeScale': -2.0,
      },
    );
    expect(g.data.greasyGold, greaterThanOrEqualTo(0));
    expect(Weapon.values, contains(g.data.equipped));
    g.startRun();
    for (var i = 0; i < 300; i++) {
      g.update(1 / 30);
    }
    expectFinite(g);
  });

  for (final size in [
    Vector2(320, 568), // iPhone SE (1st gen)
    Vector2(360, 640), // small Android
    Vector2(430, 932), // large notched phone
    Vector2(768, 1024), // iPad portrait
    Vector2(1024, 768), // landscape
  ]) {
    testWidgets('a run plays on a ${size.x.toInt()}x${size.y.toInt()} screen', (
      tester,
    ) async {
      peaks.clear();
      final g = await boot(tester, screen: size);
      g.debugBot('average');
      g.startRun();
      for (var t = 0.0; t < 90; t += 1 / 30) {
        g.update(1 / 30);
        sample(g);
      }
      expectFinite(g);
      expectBounded();
      // Every live target is somewhere sensible relative to this screen.
      for (final t in g.targets) {
        expect(t.x, inInclusiveRange(-size.x, size.x * 2));
      }
    });
  }

  test('ending shake follows Screen Shake and Reduced Motion only', () {
    // Regression: No-Shake Mode (tap to unclog) used to zero this.
    expect(endingShakeAmplitude(0, screenShake: 1, calm: false), 14);
    expect(endingShakeAmplitude(0, screenShake: 0.5, calm: false), 7);
    expect(endingShakeAmplitude(0, screenShake: 0, calm: false), 0);
    expect(endingShakeAmplitude(0, screenShake: 1, calm: true), 0);
    expect(endingShakeAmplitude(1, screenShake: 1, calm: false), 0);
  });

  testWidgets('store review: system sheet only, asked once, never gated', (
    tester,
  ) async {
    var asked = 0;
    final original = YeehawGame.storeReview;
    YeehawGame.storeReview = () async => asked++;
    addTearDown(() => YeehawGame.storeReview = original);
    final g = await boot(
      tester,
      prefs: {'yp.runsCompleted': Tuning.ratePromptAfterRuns - 1},
    );
    g.overlays.addEntry(YeehawGame.ovReceipt, (_, _) => const SizedBox());
    for (var run = 0; run < 3; run++) {
      g.startRun();
      for (var i = 0; i < 30 * 400 && g.state != GameState.gameOver; i++) {
        g.update(1 / 30);
      }
      for (var i = 0; i < 30 * 5; i++) {
        g.update(1 / 30);
      }
      // No custom pre-prompt ever appears.
      expect(g.overlays.isActive(YeehawGame.ovRate), isFalse);
    }
    expect(asked, 1);
    expect(g.data.ratePromptDone, isTrue);
  });
}

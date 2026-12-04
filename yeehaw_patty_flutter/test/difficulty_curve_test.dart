// The difficulty curve: every wave a little harder than the last, never a
// wall. New ideas arrive one wave at a time, specials and hazards don't stack,
// and the comedy encounters (Linda, the UFO, the tiny aliens) never change it.
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/components/target.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/tuning.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<YeehawGame> playing(WidgetTester tester) async {
    SoundManager.enabled = false;
    SharedPreferences.setMockInitialValues({
      'yp.hasSeenIntro': true,
      'yp.hasCompletedTutorial': true,
      'yp.runsCompleted': 3,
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
    return game;
  }

  const specials = {
    TargetKind.ranch,
    TargetKind.ghostPepper,
    TargetKind.sliderBox,
  };

  /// Plays the regular part of [wave] hands-off (hats topped up so the run
  /// never ends), recording which kinds showed up and the most specials or
  /// hazards that were ever live at once.
  ({Set<TargetKind> kinds, int maxSpecials}) watchWave(
    YeehawGame game,
    int wave,
  ) {
    final kinds = <TargetKind>{};
    var maxSpecials = 0;
    game.debugStartAtWave(wave);
    for (var t = 0.0; t < Tuning.waveLength - 0.5; t += 1 / 30) {
      game.lives = 3;
      game.update(1 / 30);
      if (game.wavePart != WavePart.regular) break;
      for (final x in game.targets) {
        if (!x.dead) kinds.add(x.kind);
      }
      final live =
          game.targets
              .where((x) => !x.dead && specials.contains(x.kind))
              .length +
          (game.machineActive ? 1 : 0);
      if (live > maxSpecials) maxSpecials = live;
    }
    return (kinds: kinds, maxSpecials: maxSpecials);
  }

  test('each wave is a small, even step harder: no walls', () {
    final iv = YeehawGame.waveIntervals;
    expect(iv.length, 10);
    expect(iv.first, 1.65, reason: 'Wave 1 plays as before');
    for (var w = 1; w < iv.length; w++) {
      final step = iv[w] / iv[w - 1];
      // About 3% more burgers a wave (it was 7%: with realistic reaction
      // times Waves 5-9 were walls; docs/DIFFICULTY.md).
      expect(step, inInclusiveRange(0.95, 0.99), reason: 'Wave ${w + 1}');
    }
    // Speed climbs by the same amount every wave: Wave 10 is ~1.27x Wave 1.
    expect(1 + 9 * Tuning.speedPerWave, closeTo(1.27, 0.01));
  });

  test("a rhythm wave's busiest moment is never denser than two waves on", () {
    final iv = YeehawGame.waveIntervals;
    for (var w = 3; w <= 7; w++) {
      var busiest = double.infinity;
      for (var clock = 0.0; clock < Tuning.waveLength; clock += 0.1) {
        final pace = YeehawGame.rhythmPaceAt(w, clock);
        if (pace < busiest) busiest = pace;
      }
      // Wave 7's stampede sends burgers in pairs: count each pair as two.
      final perBurger = iv[w - 1] * busiest / (w == 7 ? 2 : 1);
      final later = iv[(w + 1).clamp(0, 9)];
      expect(perBurger, greaterThanOrEqualTo(later * 0.95), reason: 'Wave $w');
    }
  });

  test('the Fever Dream is a reward, not a wall', () {
    expect(Tuning.feverSpawn, greaterThanOrEqualTo(0.85));
    expect(Tuning.feverPace, lessThan(1));
    expect(Tuning.feverSwirl, lessThanOrEqualTo(30));
  });

  test('backdrops change the look, never the rules', () {
    // Only readability depends on the location: the busiest painting is
    // dimmed most, and nothing gameplay-related is keyed to it.
    expect(
      Tuning.backdropDim(Location.countyFair),
      greaterThan(Tuning.backdropDim(Location.gasStation)),
    );
    expect(Tuning.backdropDim(Location.fastFoodRestaurant), 0);
  });

  testWidgets('one new idea per wave, and specials never pile up', (
    tester,
  ) async {
    final game = await playing(tester);
    final seen = <int, Set<TargetKind>>{};
    var worst = 0;
    for (var round = 0; round < 3; round++) {
      for (final w in [3, 4, 5, 6, 8]) {
        final r = watchWave(game, w);
        (seen[w] ??= {}).addAll(r.kinds);
        if (r.maxSpecials > worst) worst = r.maxSpecials;
      }
    }
    expect(seen[3], isNot(contains(TargetKind.ranch)));
    expect(seen[4], isNot(contains(TargetKind.ghostPepper)));
    expect(seen[4], isNot(contains(TargetKind.sliderBox)));
    expect(seen[5], isNot(contains(TargetKind.sliderBox)));
    expect(worst, lessThanOrEqualTo(1), reason: 'one special at a time');
  });

  testWidgets('every wave opens gently, and a lost hat buys a breather', (
    tester,
  ) async {
    final game = await playing(tester);
    game.debugStartAtWave(6);
    // The warm-up stretches the spawn timer at the top of the wave and
    // eases to full pace. (Checked directly: counting spawns was noisy,
    // because an unshot screen fills to its cap and stops spawning.)
    final paces = <double>[];
    while (game.waveClock < Tuning.waveWarmUp + 1 &&
        game.wavePart == WavePart.regular) {
      game.lives = 3;
      paces.add(game.debugWarmUp);
      game.update(1 / 30);
    }
    expect(paces.first, closeTo(Tuning.warmUpStart, 0.05));
    expect(Tuning.warmUpStart, greaterThan(1));
    for (var i = 1; i < paces.length; i++) {
      expect(paces[i], lessThanOrEqualTo(paces[i - 1]), reason: 'eases');
    }
    expect(paces.last, 1, reason: 'full pace once warmed up');
    expect(Tuning.hitBreather, greaterThan(1));
  });

  testWidgets('Linda, the UFO and the tiny aliens leave difficulty alone', (
    tester,
  ) async {
    final game = await playing(tester);
    game.debugStartAtWave(4);
    game.update(1 / 30);
    final speed = game.debugSpeed;
    final interval = game.debugSpawnInterval;
    game.linda
      ..wait = 0
      ..update(0.01, allowed: true, screenWidth: game.size.x)
      ..isCameo = false
      ..x = game.size.x * 0.4;
    expect(game.debugLindaUfo(), isTrue);
    final lives = game.lives;
    for (var t = 0.0; t < 9; t += 1 / 30) {
      game.targets.clear(); // just the show: nothing else on the road
      game.update(1 / 30);
      // Same wave, same speed, same spawn pace while the show plays.
      expect(game.debugSpeed, speed);
      expect(game.debugSpawnInterval, interval);
    }
    expect(game.aliens, isNotNull, reason: 'the tiny aliens are out');
    expect(game.lives, lives, reason: 'they cost nothing');
    // The aliens are never targets: nothing to shoot, nothing to lose.
    expect(TargetKind.values.map((k) => k.name), isNot(contains('alien')));
  });
}

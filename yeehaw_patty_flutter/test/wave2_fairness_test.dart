// Wave 2 sequencing and clog fairness (consolidated audit, item 5).
// Gameplay audit: drives a real game (real art, real input path) through
// the situations most likely to feel unfair or break: rapid taps, targets
// overlapping, the customer rule, pause, game over and restart.
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/components/effects.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/targets.dart';
import 'package:yeehaw_patty/game/tuning.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Steps real frames (updates are clamped to 1/20 s) so the gun cools down.
  void cool(YeehawGame game, [double seconds = 1.5]) {
    for (var t = 0.0; t < seconds; t += 1 / 20) {
      game.update(1 / 20);
    }
  }

  /// A started run on a 390 x 844 phone with the screen cleared, so each
  /// test controls exactly what's on it.
  Future<YeehawGame> playing(WidgetTester tester) async {
    SoundManager.enabled = false;
    SharedPreferences.setMockInitialValues({
      'yp.hasSeenIntro': true,
      'yp.hasCompletedTutorial': true,
      'yp.runsCompleted': 3, // past the first shift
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
    cool(game);
    game.targets.clear();
    return game;
  }

  void tap(YeehawGame game, Offset p) {
    game.pointerDown(p, pointer: 1);
    game.pointerUp(p, pointer: 1);
  }

  void run(YeehawGame game, double seconds) {
    for (var t = 0.0; t < seconds; t += 1 / 30) {
      game.update(1 / 30);
    }
  }

  testWidgets('Wave 2 adds no clog: a hot gun stays usable until Wave 3', (
    tester,
  ) async {
    final game = await playing(tester);
    game.debugStartAtWave(2);
    run(game, 4);
    game.heat = 0.999;
    tap(game, const Offset(200, 300));
    expect(game.clogged, isFalse);
    expect(Tuning.clogFromWave, 3);
    expect(Tuning.vendingFromWave, 3);

    game.debugStartAtWave(3);
    run(game, 4);
    game.heat = 0.999;
    tap(game, const Offset(200, 300));
    expect(game.clogged, isTrue);
  });

  testWidgets('nothing new arrives while the gun is clogged', (tester) async {
    final game = await playing(tester);
    game.debugStartAtWave(3);
    run(game, 4);
    game.targets.clear();
    game.clogged = true;
    run(game, 6);
    expect(game.targets, isEmpty);

    game.clogged = false; // control: the same wave does spawn
    run(game, 6);
    expect(game.targets, isNotEmpty);
  });

  testWidgets('a burger reaching Patty while she is clogged costs no hat', (
    tester,
  ) async {
    final game = await playing(tester);
    game.debugStartAtWave(3);
    run(game, 4);
    game.targets.clear();
    final lives = game.lives;
    final t = game.debugPlace(
      TargetKind.classic,
      const Offset(195, 600),
      motion: Motion.road,
    )..progress = 0.95;
    game.clogged = true;
    for (var i = 0; i < 30 * 20 && !t.dead; i++) {
      game.update(1 / 30);
    }
    expect(t.dead, isTrue);
    expect(game.lives, lives);
  });

  testWidgets('a tap on a burger in front of Alvie shoots it', (tester) async {
    final game = await playing(tester);
    final r = game.debugAlvieRect;
    final pets = game.alviePetsThisRun;
    final b = game.debugPlace(TargetKind.classic, r.center);
    tap(game, r.center);
    expect(b.dead, isTrue);
    expect(game.alviePetsThisRun, pets);
    cool(game);
    game.targets.clear();
    tap(game, r.center); // empty: that's a pet
    expect(game.alviePetsThisRun, pets + 1);
  });

  testWidgets('with ranch on the lens, a swipe across a burger never shoots', (
    tester,
  ) async {
    final game = await playing(tester);
    game.ranchGlobs.add(RanchGlob(195, 300, 160));
    final b = game.debugPlace(TargetKind.classic, const Offset(195, 420));
    game.pointerDown(Offset(b.x - 40, b.y), pointer: 1);
    for (var i = 0; i < 8; i++) {
      game.pointerMove(
        Offset(b.x - 40 + i * 10, b.y),
        const Offset(10, 0),
        pointer: 1,
      );
    }
    game.pointerUp(Offset(b.x + 40, b.y), pointer: 1);
    expect(b.dead, isFalse);
    // A quick, still tap there does shoot.
    tap(game, Offset(b.x, b.y));
    expect(b.dead, isTrue);
  });

  testWidgets('a fast weapon on a boss flashes it at most 3 times a second', (
    tester,
  ) async {
    final game = await playing(tester);
    game.data.addGold(999);
    game.data.purchase(Weapon.mustardRepeater);
    game.weapon = Weapon.mustardRepeater;
    final boss = game.debugPlace(TargetKind.customer, const Offset(195, 400));
    var starts = 0;
    var prev = 0.0;
    var shots = 0;
    for (var i = 0; i < 60; i++) {
      // 30 frames a second for 2 s, a tap every frame.
      final before = game.lastShotTime;
      tap(game, Offset(boss.x, boss.y));
      if (game.lastShotTime != before) shots++;
      if (boss.flash > prev + 0.5) starts++; // a flash began on this shot
      game.heat = 0;
      game.update(1 / 30);
      prev = boss.flash;
      if (boss.dead) break;
    }
    expect(shots, greaterThan(8), reason: 'the weapon must fire fast');
    expect(starts, lessThanOrEqualTo(7)); // 2 s at <= 3/s (+1 edge)
  });
}

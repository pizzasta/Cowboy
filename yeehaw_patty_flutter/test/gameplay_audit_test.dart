// Gameplay audit: drives a real game (real art, real input path) through
// the situations most likely to feel unfair or break: rapid taps, targets
// overlapping, the customer rule, pause, game over and restart.
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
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

  testWidgets('a second tap inside the gun cooldown does not fire', (
    tester,
  ) async {
    final game = await playing(tester);
    final a = game.debugPlace(TargetKind.classic, const Offset(120, 380));
    final b = game.debugPlace(TargetKind.classic, const Offset(280, 380));
    tap(game, Offset(a.x, a.y));
    tap(game, Offset(b.x, b.y)); // same instant: still cooling down
    expect(a.dead, isTrue);
    expect(b.dead, isFalse, reason: 'rapid taps must respect the cooldown');
    cool(game);
    tap(game, Offset(b.x, b.y));
    expect(b.dead, isTrue);
  });

  testWidgets('a burger on top of a salad always takes the shot', (
    tester,
  ) async {
    final game = await playing(tester);
    final lives = game.lives;
    const at = Offset(200, 400);
    final salad = game.debugPlace(TargetKind.salad, at);
    final burger = game.debugPlace(TargetKind.classic, at + const Offset(6, 4));
    tap(game, at);
    expect(burger.dead, isTrue);
    expect(salad.dead, isFalse);
    expect(game.saladsShot, 0);
    expect(game.lives, lives);
  });

  testWidgets('a burger in front of the customer always takes the shot', (
    tester,
  ) async {
    final game = await playing(tester);
    final lives = game.lives;
    const at = Offset(200, 420);
    final customer = game.debugPlace(TargetKind.customer, at);
    final burger = game.debugPlace(
      TargetKind.classic,
      at + const Offset(0, 10),
    );
    tap(game, at);
    expect(burger.dead, isTrue);
    expect(customer.dead, isFalse);
    expect(game.customersShot, 0);
    expect(game.lives, lives);
  });

  testWidgets('the customer: a near-miss is free, a real shot costs one hat', (
    tester,
  ) async {
    final game = await playing(tester);
    final lives = game.lives;
    final c = game.debugPlace(TargetKind.customer, const Offset(195, 420));
    // Inside a burger's forgiveness margin but outside her body.
    tap(game, Offset(c.x + c.radius * 0.95, c.y));
    expect(game.customersShot, 0);
    expect(game.lives, lives);
    cool(game, 0.5);
    tap(game, Offset(c.x, c.y));
    expect(game.customersShot, 1);
    expect(game.lives, lives - 1);
    // A panicked second tap inside the grace window costs nothing more.
    cool(game, 0.5);
    tap(game, Offset(c.x, c.y));
    expect(game.lives, lives - 1);
  });

  testWidgets("a paid weapon's aim forgiveness lands, and is counted", (
    tester,
  ) async {
    final game = await playing(tester);
    final spatula = Weapon.goldenSpatula;
    game.data.addGold(spatula.cost);
    game.data.purchase(spatula);
    game.data.equip(spatula);
    game.weapon = spatula; // the run picks its gun at the start
    final b = game.debugPlace(TargetKind.classic, const Offset(200, 400));
    // Outside the normal thumb margin, inside the Spatula's extra margin.
    final reach = b.radius + Tuning.touchSlop + spatula.burgerAimBonus - 2;
    tap(game, Offset(b.x + reach, b.y));
    expect(b.dead, isTrue);
    expect(game.aimSaves, 1);
    // A dead-centre hit is not a "save".
    cool(game, 0.3);
    final c = game.debugPlace(TargetKind.classic, const Offset(200, 400));
    tap(game, Offset(c.x, c.y));
    expect(c.dead, isTrue);
    expect(game.aimSaves, 1);
  });

  testWidgets('the free gun gets no extra forgiveness', (tester) async {
    final game = await playing(tester);
    final b = game.debugPlace(TargetKind.classic, const Offset(200, 400));
    final reach =
        b.radius + Tuning.touchSlop + Weapon.goldenSpatula.burgerAimBonus - 2;
    tap(game, Offset(b.x + reach, b.y));
    expect(b.dead, isFalse);
    expect(game.aimSaves, 0);
  });

  testWidgets('a second thumb fires while the first is still down', (
    tester,
  ) async {
    // Alternating thumbs overlap constantly; the overlapping tap must count.
    final game = await playing(tester);
    final a = game.debugPlace(TargetKind.classic, const Offset(110, 380));
    final b = game.debugPlace(TargetKind.classic, const Offset(290, 380));
    game.pointerDown(Offset(a.x, a.y), pointer: 1); // left thumb, held
    expect(a.dead, isTrue);
    cool(game, 0.2);
    game.pointerDown(Offset(b.x, b.y), pointer: 2); // right thumb
    expect(b.dead, isTrue);
    game.pointerUp(Offset(b.x, b.y), pointer: 2);
    game.pointerUp(Offset(a.x, a.y), pointer: 1);
    // And the first thumb still works normally afterwards.
    cool(game, 0.2);
    final c = game.debugPlace(TargetKind.classic, const Offset(200, 380));
    tap(game, Offset(c.x, c.y));
    expect(c.dead, isTrue);
  });

  testWidgets('taps do nothing while paused, and play resumes cleanly', (
    tester,
  ) async {
    final game = await playing(tester);
    final b = game.debugPlace(TargetKind.classic, const Offset(200, 400));
    game.pause();
    expect(game.state, GameState.paused);
    tap(game, Offset(b.x, b.y));
    expect(b.dead, isFalse);
    game.resume();
    expect(game.state, GameState.playing);
    cool(game, 0.1);
    tap(game, Offset(b.x, b.y));
    expect(b.dead, isTrue);
  });

  testWidgets(
    'losing the last hat ends in a receipt, and RIDE AGAIN is fresh',
    (tester) async {
      final game = await playing(tester);
      game.lives = 1;
      final s = game.debugPlace(TargetKind.salad, const Offset(200, 400));
      tap(game, Offset(s.x, s.y));
      expect(game.lives, 0);
      cool(game, 3); // the game-over beat plays out
      expect(game.state, GameState.gameOver);
      expect(game.lastRun, isNotNull);
      expect(game.lastRun!.epitaph, isNotEmpty);
      game.startRun();
      expect(game.state, GameState.playing);
      expect(game.lives, Tuning.startingLives);
      expect(game.saladsShot, 0);
    },
  );
}

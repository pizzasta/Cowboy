// Each weapon's identity, the economy and the pacing systems added in the
// balance pass, driven through the real game and input path.
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/components/target.dart';
import 'package:yeehaw_patty/game/targets.dart';
import 'package:yeehaw_patty/game/tuning.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void cool(YeehawGame game, [double seconds = 1.5]) {
    for (var t = 0.0; t < seconds; t += 1 / 20) {
      game.update(1 / 20);
    }
  }

  void tap(YeehawGame game, Offset p) {
    game.pointerDown(p, pointer: 1);
    game.pointerUp(p, pointer: 1);
  }

  Future<YeehawGame> playing(
    WidgetTester tester, {
    Map<String, Object> prefs = const {},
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
    game.onGameResize(Vector2(390, 844));
    game.startRun();
    cool(game);
    game.targets.clear();
    return game;
  }

  testWidgets('a Mustard Repeater kill slows the burgers around it', (
    tester,
  ) async {
    final game = await playing(tester);
    game.weapon = Weapon.mustardRepeater;
    final a = game.debugPlace(TargetKind.classic, const Offset(150, 400));
    final near = game.debugPlace(TargetKind.classic, const Offset(230, 420));
    final far = game.debugPlace(TargetKind.classic, const Offset(380, 120));
    tap(game, Offset(a.x, a.y));
    expect(a.dead, isTrue);
    expect(near.mustard, closeTo(Tuning.mustardTime, 0.001));
    expect(far.mustard, 0);
  });

  testWidgets('mustard slows a zipping 99¢ Special too', (tester) async {
    final game = await playing(tester);
    final a = game.debugPlace(TargetKind.classic, const Offset(150, 400));
    Target zipper() => game.debugPlace(
      TargetKind.ninetyNine,
      const Offset(230, 420),
      motion: Motion.zip,
    )..speed = 120;
    final zip = zipper(), free = zipper();
    zip.mustard = Tuning.mustardTime;
    final x0 = zip.x, f0 = free.x;
    game.update(1 / 30);
    expect(a.dead, isFalse);
    expect(
      (zip.x - x0).abs(),
      closeTo((free.x - f0).abs() * Tuning.mustardSpeed, 0.01),
    );
  });

  testWidgets('a Golden Spatula kill knocks down the nearest burger', (
    tester,
  ) async {
    final game = await playing(tester);
    game.weapon = Weapon.goldenSpatula;
    final a = game.debugPlace(TargetKind.classic, const Offset(150, 400));
    final near = game.debugPlace(TargetKind.classic, const Offset(230, 420));
    final other = game.debugPlace(TargetKind.classic, const Offset(250, 300));
    final salad = game.debugPlace(TargetKind.salad, const Offset(110, 470));
    final lives = game.lives;
    tap(game, Offset(a.x, a.y));
    expect(a.dead, isTrue);
    expect(near.dead, isTrue, reason: 'the nearest burger is bowled over');
    expect(
      other.dead,
      isFalse,
      reason: 'one burger per kill, and no chain reaction',
    );
    expect(salad.dead, isFalse, reason: 'hazards are never touched');
    expect(game.lives, lives);
  });

  testWidgets('the Ketchup Cannon staggers a Double Bacon', (tester) async {
    final game = await playing(tester);
    game.weapon = Weapon.ketchupCannon;
    final db = game.debugPlace(TargetKind.doubleBacon, const Offset(200, 400));
    tap(game, Offset(db.x, db.y));
    expect(db.cracked, isTrue);
    expect(db.dead, isFalse, reason: 'two hits, like every other weapon');
    expect(db.mustard, closeTo(Tuning.ketchupStagger, 0.001));
  });

  testWidgets('the Rusty Six-Shooter has no splash perk', (tester) async {
    final game = await playing(tester);
    final a = game.debugPlace(TargetKind.classic, const Offset(150, 400));
    final near = game.debugPlace(TargetKind.classic, const Offset(230, 420));
    tap(game, Offset(a.x, a.y));
    expect(a.dead, isTrue);
    expect(near.dead, isFalse);
    expect(near.mustard, 0);
  });

  testWidgets('run gold is paid at the economy rate', (tester) async {
    final game = await playing(tester);
    final per = TargetKind.classic.reward.$2 * Tuning.goldRate;
    final kills = (1 / per).ceil() * 2;
    for (var i = 0; i < kills; i++) {
      final t = game.debugPlace(TargetKind.classic, const Offset(200, 400));
      tap(game, Offset(t.x, t.y));
      expect(t.dead, isTrue);
      cool(game, 0.3);
      game.targets.removeWhere((t) => t.dead);
    }
    expect(game.goldEarned, (kills * per).floor());
    expect(YeehawGame.baseGold(100), (100 * Tuning.goldRate).round());
  });

  group('rough-patch assist', () {
    test('starts after repeated early deaths and ends at Wave 7', () async {
      SharedPreferences.setMockInitialValues({});
      final data = await GameData.load();
      for (var i = 0; i < Tuning.roughPatchAfter - 1; i++) {
        data.recordRun(score: 0, gold: 0, wave: 5);
      }
      expect(data.roughPatchAssist, 0);
      data.recordRun(score: 0, gold: 0, wave: 4);
      expect(data.roughPatchAssist, greaterThan(0));
      for (var i = 0; i < Tuning.roughPatchRamp; i++) {
        data.recordRun(score: 0, gold: 0, wave: 6);
      }
      expect(data.roughPatchAssist, 1);
      // Persisted with the save.
      expect((await GameData.load()).roughPatchAssist, 1);
      data.recordRun(score: 0, gold: 0, wave: Tuning.roughPatchClearWave);
      expect(data.roughPatchAssist, 0);
    });

    testWidgets('a struggling player gets it; challenge runs do not', (
      tester,
    ) async {
      final game = await playing(tester, prefs: {'yp.roughShifts': 10});
      expect(game.roughPatch, 1);
      game.data.toggleModifier(ShiftModifier.understaffed);
      game.startRun();
      expect(game.roughPatch, 0, reason: 'chosen hardship is respected');
    });

    testWidgets('players who reach Wave 7 never see it', (tester) async {
      final game = await playing(tester);
      expect(game.roughPatch, 0);
    });
  });

  test('Waves 3-7 each have a named rhythm', () {
    expect(YeehawGame.waveRhythms.keys, [3, 4, 5, 6, 7]);
    expect(YeehawGame.waveRhythms.values.toSet().length, 5);
  });

  test('saves from before the rebalance keep weapons and gold', () async {
    SharedPreferences.setMockInitialValues({
      'yp.greasyGold': 37,
      'yp.unlockedWeapons': ['rustySixShooter', 'goldenSpatula'],
      'yp.equippedWeapon': 'goldenSpatula',
    });
    final data = await GameData.load();
    expect(data.greasyGold, 37);
    expect(data.isUnlocked(Weapon.goldenSpatula), isTrue);
    expect(data.equipped, Weapon.goldenSpatula);
  });
}

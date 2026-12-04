// Balance simulation: the human-like bot plays many full runs against the
// real game rules (real art, real spawns, no rendering), headless and fast.
//
// Not part of a plain `flutter test` (the file name has no _test suffix). Run:
//   SIM_SKILL=average SIM_RUNS=40 SIM_OUT=/tmp/avg.json \
//     flutter test test/balance/balance_sim.dart
// Optional: SIM_DIFFICULTY=casual|classic|outlaw, SIM_WEAPON=mustardRepeater, SIM_START_WAVE=11 (the extended story; add SIM_NIGHT=1 for Night Shift),
//           SIM_SEED=7, SIM_CAP=1500 (seconds of game time per run).
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final env = Platform.environment;
  final skill = env['SIM_SKILL'] ?? 'average';
  final runs = int.parse(env['SIM_RUNS'] ?? '10');
  final out = env['SIM_OUT'] ?? '/tmp/yp_balance.json';
  final weaponName = env['SIM_WEAPON'];
  final startWave = int.tryParse(env['SIM_START_WAVE'] ?? '');
  final cap = double.parse(env['SIM_CAP'] ?? '1500');

  testWidgets('balance simulation: $skill x $runs', (tester) async {
    SoundManager.enabled = false;
    SharedPreferences.setMockInitialValues({
      'yp.hasSeenIntro': true,
      'yp.hasCompletedTutorial': true,
      'yp.runsCompleted': 5, // a returning player, past the first shift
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
    if (weaponName != null) {
      final w = Weapon.values.firstWhere((w) => w.name == weaponName);
      game.data.addGold(w.cost);
      game.data.purchase(w);
      game.data.equip(w);
    }
    if (startWave != null && startWave > 10) game.data.unlockNightShift();
    game.data.difficulty = Difficulty.fromId(env['SIM_DIFFICULTY']);
    game.debugBot(skill);

    final results = <Map<String, Object>>[];
    const dt = 1 / 30;
    for (var r = 0; r < runs; r++) {
      game.debugLifeLog.clear();
      game.debugClears.clear();
      // SIM_ASSIST=0 measures the game without the rough-patch assist.
      if (Platform.environment['SIM_ASSIST'] == '0') {
        game.data.save.setInt('yp.roughShifts', 0);
      }
      // SIM_NIGHT=1 plays Night Shift (its own mode); otherwise a start
      // wave past 10 is the extended story.
      if (Platform.environment['SIM_NIGHT'] == '1') {
        game.startNightShift();
      } else {
        game.startRun();
      }
      if (startWave != null) game.debugStartAtWave(startWave);
      var t = 0.0;
      final burgers0 = game.data.stat(Stat.burgersBlasted);
      var maxWave = game.wave;
      var maxHeat = 0.0;
      bool ended() =>
          game.state == GameState.gameOver ||
          (game.state == GameState.victory && game.traitor); // Healthy Choices
      while (!ended() && t < cap) {
        game.update(dt);
        t += dt;
        maxWave = math.max(maxWave, game.wave);
        maxHeat = math.max(maxHeat, game.heat);
      }
      results.add({
        'run': r,
        'skill': skill,
        'difficulty': game.difficulty.id,
        'weapon': game.data.equipped.name,
        'startWave': startWave ?? 1,
        'maxWave': maxWave,
        'endWave': game.wave,
        'part': game.wavePart.name,
        'cause': game.lastDeathCause.name,
        'clearedW10': game.debugClears.contains(10),
        'clears': List.of(game.debugClears),
        'healthyEnding': game.traitor,
        'timedOut': !ended(),
        'seconds': t.round(),
        'gold': game.goldEarned,
        'killGold': game.debugKillGold.round(),
        'burgers': game.data.stat(Stat.burgersBlasted) - burgers0,
        'score': game.score,
        'lives': List.of(game.debugLifeLog),
        'hits': game.debugBotHits,
        'assist': game.roughPatch,
        'unclogs': game.unclogs,
        'maxHeat': maxHeat,
        'salads': game.saladsShot,
        'custShot': game.customerShotDown,
        'custThrows': game.customerThrowTotal,
        'complaints': game.complaintsTotal,
      });
    }
    File(out).writeAsStringSync(jsonEncode(results));
  }, timeout: const Timeout(Duration(hours: 2)));
}

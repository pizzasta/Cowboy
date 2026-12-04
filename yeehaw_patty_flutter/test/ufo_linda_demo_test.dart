// The "UFO takes Linda" playtest scene must always play all the way through:
// Linda, the saucer, the abduction, then the tiny aliens. It once froze on the
// live web playtest because a fresh browser save counted as the player's first
// shift, which held every rare encounter, including one already started.
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/ufo_linda_demo.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// A fresh save (no shift finished yet), like a new browser on the
  /// playtest site, started straight into Wave 1.
  Future<YeehawGame> freshRun(
    WidgetTester tester, {
    bool withUfoArt = true,
  }) async {
    SoundManager.enabled = false;
    SharedPreferences.setMockInitialValues({
      'yp.hasSeenIntro': true,
      'yp.hasCompletedTutorial': true,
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
      final assets = manifest.listAssets().where(
        (a) => withUfoArt || !a.contains('encounter_ufo'),
      );
      await game.art.load(game.images, assets);
    });
    game.onGameResize(Vector2(390, 844));
    game.startRun();
    return game;
  }

  /// Plays the scene, keeping the road clear, until it finishes or 40 s pass.
  ({bool sawUfo, bool sawAliens}) play(YeehawGame game) {
    var sawUfo = false, sawAliens = false;
    for (var t = 0.0; t < 40 && !game.ufoDemo!.finished; t += 1 / 30) {
      game.targets.clear();
      game.lives = 3;
      game.update(1 / 30);
      sawUfo |= game.lindaShow;
      sawAliens |= game.aliens != null;
    }
    return (sawUfo: sawUfo, sawAliens: sawAliens);
  }

  testWidgets('on a fresh save the UFO takes Linda and the aliens come out', (
    tester,
  ) async {
    final game = await freshRun(tester);
    expect(
      game.debugWander,
      isNotNull,
      reason: 'a fresh save opens on the story (the preview takes over)',
    );
    game.debugStartUfoLindaDemo();
    final r = play(game);
    final demo = game.ufoDemo!;
    expect(demo.phase, UfoDemoPhase.done, reason: demo.log.join('\n'));
    expect(r.sawUfo, isTrue);
    expect(r.sawAliens, isTrue);
    // The slow comedic timing is kept: the saucer comes at the 6 s mark.
    expect(demo.launchedAt, closeTo(UfoLindaDemo.launchAt, 0.1));
    expect(game.linda.visible, isFalse, reason: 'she was taken');
    expect(game.linda.abducted, isTrue);
  });

  testWidgets('with the UFO art missing, a drawn saucer stands in', (
    tester,
  ) async {
    final game = await freshRun(tester, withUfoArt: false);
    expect(game.art.hasCustom('encounter_ufo'), isFalse);
    game.debugStartUfoLindaDemo();
    final r = play(game);
    final demo = game.ufoDemo!;
    expect(demo.phase, UfoDemoPhase.done, reason: demo.log.join('\n'));
    expect(demo.log.join(), contains('fallback saucer'));
    expect(r.sawAliens, isTrue);
  });

  testWidgets('if Linda wanders off, the scene brings her back, not silence', (
    tester,
  ) async {
    final game = await freshRun(tester);
    game.debugStartUfoLindaDemo();
    for (var t = 0.0; t < UfoLindaDemo.launchAt - 0.2; t += 1 / 30) {
      game.targets.clear();
      game.update(1 / 30);
    }
    game.linda.leave(); // gone just before the UFO is due
    final r = play(game);
    final demo = game.ufoDemo!;
    expect(demo.phase, UfoDemoPhase.done, reason: demo.log.join('\n'));
    expect(demo.log.join(), contains('waiting: Linda is off screen'));
    expect(r.sawAliens, isTrue);
  });
}

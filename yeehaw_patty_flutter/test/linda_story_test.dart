// Linda in the real game: her Wave 1 cameo, the UFO taking her, and the
// Missing Ranch Investigation she brings after your first ranch wipe.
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

  Future<YeehawGame> game(
    WidgetTester tester, {
    bool firstShift = false,
  }) async {
    SoundManager.enabled = false;
    SharedPreferences.setMockInitialValues({
      'yp.hasSeenIntro': true,
      'yp.hasCompletedTutorial': true,
      if (!firstShift) 'yp.runsCompleted': 3,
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
    g.onGameResize(Vector2(390, 844));
    g.startRun();
    return g;
  }

  /// Plays on with an empty road, so nothing ends the run meanwhile.
  void run(YeehawGame g, double seconds) {
    for (var t = 0.0; t < seconds; t += 1 / 30) {
      g.targets.clear();
      g.update(1 / 30);
    }
  }

  for (final first in [true, false]) {
    testWidgets('Wave 1 opens with Linda in a corner (first shift: $first)', (
      tester,
    ) async {
      final g = await game(tester, firstShift: first);
      expect(g.wave, 1);
      expect(g.linda.visible, isTrue);
      expect(g.linda.isCameo, isTrue);
      expect(LindaEncounter.openers, contains(g.linda.line));
      run(g, 2);
      expect(g.linda.visible, isTrue, reason: 'she lingers, not a flash');
    });
  }

  testWidgets('a brand-new player meets Linda when the tutorial ends', (
    tester,
  ) async {
    SoundManager.enabled = false;
    SharedPreferences.setMockInitialValues({'yp.hasSeenIntro': true});
    late YeehawGame g;
    await tester.runAsync(() async {
      g = YeehawGame(data: await GameData.load());
      for (final name in const [YeehawGame.ovTitle, YeehawGame.ovReceipt]) {
        g.overlays.addEntry(name, (_, _) => const SizedBox());
      }
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      await g.art.load(g.images, manifest.listAssets());
    });
    g.onGameResize(Vector2(390, 844));
    g.startRun();
    expect(g.state, GameState.tutorial);
    g.debugFinishTutorial();
    expect(g.wave, 1);
    expect(g.linda.visible, isTrue);
    expect(g.linda.isCameo, isTrue);
  });

  testWidgets('the UFO takes Linda completely, flies off, and she returns', (
    tester,
  ) async {
    final g = await game(tester);
    expect(g.debugLindaUfo(), isFalse, reason: 'never during the cameo');
    g.linda.isCameo = false;
    expect(g.debugLindaUfo(), isTrue);
    // The road goes quiet for the show.
    expect(g.lindaShow, isTrue);
    var sawAliens = false;
    for (var t = 0.0; t < 9; t += 1 / 30) {
      run(g, 1 / 30);
      sawAliens |= g.aliens != null;
    }
    expect(sawAliens, isTrue, reason: 'three tiny aliens fall out');
    expect(g.alvieSays.value, 'Well, there goes accounting.');
    // They walk off on their own; nothing to shoot, nothing lost.
    final lives = g.lives;
    run(g, 20);
    expect(g.aliens, isNull, reason: 'gone off screen');
    expect(g.lindaShow, isFalse);
    expect(g.lives, lives);
    expect(g.linda.visible, isFalse);
    expect(g.linda.abducted, isTrue);
    expect(g.data.save.handbookDiscoveries, contains('event.ufo.linda'));
    // Once a run, at most.
    g.linda
      ..wait = 0
      ..update(0.01, allowed: true, screenWidth: g.size.x);
    expect(LindaEncounter.afterUfo, contains(g.linda.line));
    expect(g.linda.antenna, isTrue, reason: 'back with a souvenir');
    expect(g.debugLindaUfo(), isFalse);
  });

  testWidgets('the first ranch wipe sends Linda with the ranch file', (
    tester,
  ) async {
    final g = await game(tester);
    g.linda.leave();
    g.debugRanchLead();
    // The lead brings her back within ~25 s.
    for (var t = 0.0; t < 30 && !g.linda.visible; t += 1 / 30) {
      run(g, 1 / 30);
    }
    expect(g.linda.visible, isTrue);
    expect(g.linda.ranchFolder, isTrue);
    expect(g.linda.line, 'HAS ANYONE SEEN 400 GALLONS OF RANCH?');
    final r = g.linda;
    // Tap her (she's in the background, above the burgers' lane).
    final at = Offset(r.x, g.horizonY + (g.groundY - g.horizonY) * 0.22 - 20);
    g.pointerDown(at, pointer: 1);
    g.pointerUp(at, pointer: 1);
    expect(
      g.data.save.handbookDiscoveries,
      contains(LindaDocument.missingRanch.key),
    );
  });
}

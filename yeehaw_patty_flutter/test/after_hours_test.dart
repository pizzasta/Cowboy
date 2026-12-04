// The After-Hours Special and the visibility pass: a new look for the
// fair's last wave (and clearer targets everywhere), never a new difficulty.
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/alien_scenes.dart';
import 'package:yeehaw_patty/game/components/target.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/tuning.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<YeehawGame> game(
    WidgetTester tester, {
    bool aliensKnown = true,
    Map<String, Object> prefs = const {},
  }) async {
    SoundManager.enabled = false;
    SharedPreferences.setMockInitialValues({
      'yp.hasSeenIntro': true,
      'yp.hasCompletedTutorial': true,
      'yp.runsCompleted': 3,
      ...prefs,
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
    g.onGameResize(Vector2(390, 844));
    g.startRun();
    return g;
  }

  test('outlines get stronger as the light drops, never weaker', () {
    double rim(int w, {bool ah = false}) =>
        Tuning.targetRim(wave: w, afterHours: ah, night: w > 10);
    expect(rim(2), lessThan(rim(5)));
    expect(rim(5), lessThan(rim(8)));
    expect(rim(9, ah: true), greaterThanOrEqualTo(rim(8)));
    expect(rim(11), greaterThan(rim(2)));
    // Burgers and salads are never outlined alike.
    expect(Target.rimColor, isNot(Target.rimSaladColor));
  });

  testWidgets('Wave 9 is the After-Hours Special, at Wave 9 pace', (
    tester,
  ) async {
    final g = await game(tester);
    g.debugStartAtWave(8);
    g.update(1 / 30);
    final speed8 = g.debugSpeed;
    expect(g.afterHours, isFalse);
    expect(g.debugBackdrop, 'bg_county_fair');

    g.debugStartAtWave(Tuning.afterHoursWave);
    g.update(1 / 30);
    expect(g.afterHours, isTrue);
    expect(g.debugBackdrop, 'bg_fair_night');
    // The same even step as every other wave: the dark is only a look.
    expect(g.debugSpeed - speed8, closeTo(Tuning.speedPerWave, 1e-9));
    expect(
      g.debugSpawnInterval,
      YeehawGame.waveIntervals[Tuning.afterHoursWave - 1],
    );

    // Fluorescent burgers, glowing salads: different art, different colour.
    final seen = <String>{};
    // (Up to a minute: the line thins while the glow-stick scene plays.)
    for (var t = 0.0; t < 60 && seen.length < 2; t += 1 / 30) {
      g.lives = 3;
      g.update(1 / 30);
      for (final x in g.targets) {
        if (x.kind == TargetKind.classic || x.kind == TargetKind.salad) {
          seen.add('${x.kind.name}:${x.lookAsset}');
        }
      }
    }
    expect(seen, contains('classic:glow_burger'));

    g.debugStartAtWave(YeehawGame.finalWave);
    g.update(1 / 30);
    expect(g.afterHours, isFalse, reason: 'back to the Drive-Thru');
  });

  testWidgets('after hours: glow sticks, no saucer, nobody talks over anyone', (
    tester,
  ) async {
    final g = await game(tester);
    g.debugStartAtWave(Tuning.afterHoursWave);
    AlienScene? seen;
    var maxTalking = 0, scenes = 0;
    AlienScene? last;
    for (var t = 0.0; t < 120; t += 1 / 30) {
      g.lives = 3;
      if (g.state == GameState.gamble) g.answerSupersize(false);
      // Once it's over, a while longer to be sure it doesn't come back.
      if (seen != null && g.alienScene == null && t > 90) break;
      if (g.wave != Tuning.afterHoursWave) {
        g.debugStartAtWave(Tuning.afterHoursWave);
      }
      g.update(1 / 30);
      expect(g.lindaShow, isFalse, reason: 'no abduction after level one');
      expect(g.aliens, isNull, reason: 'no saucer parade either');
      final s = g.alienScene;
      if (s != null && !identical(s, last)) {
        scenes++;
        seen = s;
      }
      last = s;
      final talking = [
        if (g.alvieSays.value != null) 'alvie',
        if (g.pattySays != null) 'patty',
        if (g.linda.visible && g.linda.line != null) 'linda',
      ];
      if (talking.length > maxTalking) maxTalking = talking.length;
    }
    expect(scenes, 1);
    expect(seen!.kind, AlienSceneKind.glowParty);
    expect(seen.done, isTrue);
    expect(seen.nervousLit, isTrue, reason: 'he got it lit in the end');
    expect(seen.gifted, isTrue, reason: 'Linda has her glowing antennae');
    expect(maxTalking, lessThanOrEqualTo(1));
  });

  testWidgets('High Visibility: bold outlines, same game', (tester) async {
    final off = await game(tester);
    off.debugStartAtWave(8);
    off.update(1 / 30);
    final speed = off.debugSpeed, interval = off.debugSpawnInterval;

    final on = await game(tester, prefs: {'yp.highVisibility': true});
    expect(on.data.highVisibility, isTrue);
    on.debugStartAtWave(8);
    on.update(1 / 30);
    expect(on.debugSpeed, speed);
    expect(on.debugSpawnInterval, interval);
    on.data.highVisibility = false;
    expect(on.data.save.highVisibility, isFalse, reason: 'it saves');
  });
}

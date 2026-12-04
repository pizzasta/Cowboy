// The Story Director across the whole campaign: a brand-new player plays
// from their first Wave 1 to the Mothership (Waves 1-30) the normal way,
// and every story moment is audited as it begins: never on top of a boss,
// a hazard, the Fever Dream or an announcement; never skipped; and no hat
// is ever lost while the player is meant to be watching.
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/chapters.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/story_director.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<YeehawGame> newPlayer(WidgetTester tester, Difficulty d) async {
    SoundManager.enabled = false;
    SharedPreferences.setMockInitialValues({
      'yp.hasSeenIntro': true,
      'yp.hasCompletedTutorial': true,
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
        YeehawGame.ovChapters,
      ]) {
        g.overlays.addEntry(name, (_, _) => const SizedBox());
      }
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      await g.art.load(g.images, manifest.listAssets());
    });
    g.data.difficulty = d;
    g.onGameResize(Vector2(390, 844));
    return g;
  }

  testWidgets('Waves 1-30: every story moment in a lull, none skipped, '
      'no hat lost watching', (tester) async {
    final g = await newPlayer(tester, Difficulty.casual);
    g.debugBot('skilled');
    g.debugStoryInHarness = true;
    g.startRun();
    var hatsLostWatching = 0;
    var lives = g.lives;
    final beatWaves = <int>{};
    for (var i = 0; i < 30 * 3000; i++) {
      if (g.state == GameState.gamble) g.answerSupersize(false);
      g.update(1 / 30);
      if (g.lives < lives &&
          StoryDirector.protects(g.debugStoryStage) &&
          g.inRun) {
        hatsLostWatching++;
      }
      lives = g.lives;
      if (g.debugClears.contains(YeehawGame.storyFinale)) break;
      if (g.state == GameState.gameOver) break;
    }
    final log = g.debugStoryLog;
    expect(
      g.debugClears,
      contains(YeehawGame.storyFinale),
      reason: 'the run reaches the end of the story',
    );
    final what = log.map((e) => e['what']).toList();
    // Wave 1's UFO, then each place's alien scene.
    expect(what, contains('ufo'));
    expect(log.firstWhere((e) => e['what'] == 'ufo')['wave'], 1);
    expect(what, contains('scene:gasPump'));
    expect(what, contains('scene:judging'));
    for (final e in log) {
      final at = '${e['what']} in Wave ${e['wave']} at ${e['clock']}';
      expect(e['hazard'], isFalse, reason: '$at: on top of a hazard');
      expect(e['fever'], isFalse, reason: '$at: in the Fever Dream');
      if (e['fallback'] != true) {
        expect(e['boss'], isFalse, reason: '$at: on top of a boss');
        expect(e['announcing'], isFalse, reason: '$at: over an announcement');
      }
      if (e['what'] == 'beat') beatWaves.add(e['wave']! as int);
    }
    // Every story wave of the extended campaign got its conversation.
    for (var w = 11; w <= YeehawGame.storyFinale; w++) {
      if (g.debugHasStoryBeat(w)) {
        expect(beatWaves, contains(w), reason: 'Wave $w told its story');
      }
    }
    expect(hatsLostWatching, 0);
    expect(Chapter.values.length, 10);
  });
}

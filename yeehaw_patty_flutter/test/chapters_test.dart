// The extended story campaign: chapters, checkpoints, save migration, the
// Night Shift split, Continue the Story after Wave 10 and the Wave 25 finale.

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/chapters.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/save_manager.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<YeehawGame> game(
    WidgetTester tester, {
    Map<String, Object> save = const {},
  }) async {
    SoundManager.enabled = false;
    SharedPreferences.setMockInitialValues({
      'yp.hasSeenIntro': true,
      'yp.hasCompletedTutorial': true,
      'yp.runsCompleted': 5,
      ...save,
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
    g.onGameResize(Vector2(390, 844));
    return g;
  }

  group('the campaign map', () {
    test('ten chapters, Waves 1-30, no gaps and no overlaps', () {
      var next = 1;
      for (final c in Chapter.values) {
        expect(
          c.startWave,
          next,
          reason: '${c.name} starts where the last ended',
        );
        expect(c.endWave, greaterThanOrEqualTo(c.startWave));
        next = c.endWave + 1;
      }
      expect(next - 1, Chapter.finaleWave);
      expect(Chapter.finaleWave, YeehawGame.storyFinale);
      // The original ten waves keep their numbers and places.
      expect(Chapter.showdown.startWave, YeehawGame.finalWave);
      for (var w = 1; w <= 10; w++) {
        expect(Location.forWave(w), Location.forWave(w, night: true));
      }
      // Three waves per new place, boss on the third; the secret last
      // place (the Mothership) has five, Waves 26-30.
      expect(Chapter.values.length, 10);
      expect(Chapter.twistWave, 25);
      expect(Chapter.mothership.startWave, 26);
      expect(Chapter.mothership.endWave, 30);
      expect(Chapter.values.where((c) => c.isSecret), [Chapter.mothership]);
      for (final c in Chapter.values.where((c) => c.isExpansion)) {
        expect(c.endWave - c.startWave, c.isSecret ? 4 : 2);
        for (var w = c.startWave; w <= c.endWave; w++) {
          expect(Location.forWave(w), c.location);
          expect(Chapter.forWave(w), c);
        }
      }
      // Night Shift stays at the original three places.
      for (var w = 11; w <= 60; w++) {
        expect(Location.classic, contains(Location.forWave(w, night: true)));
      }
    });
  });

  group('save migration (v2 -> v3)', () {
    Future<SaveManager> migrated(Map<String, Object> old) async {
      SharedPreferences.setMockInitialValues({'yp.saveVersion': 2, ...old});
      return SaveManager.load();
    }

    test('a brand-new save starts at Chapter 1', () async {
      final s = await migrated({});
      expect(s.getInt(SaveManager.kChapterReached), 1);
    });

    test('the furthest original wave becomes the checkpoint', () async {
      for (final (wave, chapter) in [(2, 1), (4, 2), (8, 3), (9, 3), (10, 4)]) {
        final s = await migrated({'yp.highestWave': wave});
        expect(
          s.getInt(SaveManager.kChapterReached),
          chapter,
          reason: 'W$wave',
        );
      }
    });

    test('beaten Wave 10: straight on to the Motel, Chapters 1-4 ticked; '
        'Night Shift waves never unlock story chapters', () async {
      final s = await migrated({
        'yp.highestWave': 31, // a long Night Shift
        'yp.hasUnlockedNightShift': true,
        'yp.greasyGold': 1234,
        'yp.unlockedWeapons': ['mustardRepeater'],
      });
      expect(s.getInt(SaveManager.kChapterReached), Chapter.motel.number);
      expect(
        s.getStringList(SaveManager.kChaptersCleared),
        containsAll(['driveThru', 'gasStation', 'countyFair', 'showdown']),
      );
      // Nothing else is touched.
      expect(s.getInt('yp.greasyGold'), 1234);
      expect(s.getStringList('yp.unlockedWeapons'), ['mustardRepeater']);
      expect(s.getInt('yp.highestWave'), 31);
    });

    test('a migration never moves a player backwards', () async {
      final s = await migrated({
        'yp.highestWave': 3,
        SaveManager.kChapterReached: 8,
      });
      expect(s.getInt(SaveManager.kChapterReached), 8);
    });
  });

  testWidgets('a chapter starts at its first wave and place, locked ones '
      'cannot', (tester) async {
    final g = await game(tester, save: {SaveManager.kChapterReached: 5});
    g.startChapter(Chapter.corporate); // not reached
    expect(g.state, isNot(GameState.playing));
    g.startChapter(Chapter.motel);
    expect(g.state, GameState.playing);
    expect(g.wave, 11);
    expect(g.propField.location, Location.motel);
    expect(g.storyExpansion, isTrue);
    expect(g.nightShift, isFalse);
  });

  testWidgets('reaching a chapter saves it for good; losing there means '
      'RETRY CHAPTER from its first wave, not Wave 1', (tester) async {
    final g = await game(tester, save: {SaveManager.kChapterReached: 8});
    g.startChapter(Chapter.factory);
    g.debugStartAtWave(23); // reached Corporate
    expect(g.data.chapterReached, Chapter.corporate);
    // A reload keeps it.
    late GameData again;
    await tester.runAsync(() async => again = await GameData.load());
    expect(again.chapterReached, Chapter.corporate);
    g.debugStartAtWave(24);
    // Nobody shoots: the shift ends at Wave 24.
    for (var i = 0; i < 30 * 400 && g.state != GameState.gameOver; i++) {
      g.update(1 / 30);
    }
    expect(g.state, GameState.gameOver);
    expect(g.lastChapter, Chapter.corporate);
    g.retryChapter();
    expect(g.wave, 23);
    expect(g.propField.location, Location.corporate);
  });

  testWidgets('Night Shift is its own mode: the original places, 2x gold, '
      'and it never unlocks story chapters', (tester) async {
    final g = await game(tester, save: {'yp.hasUnlockedNightShift': true});
    final before = g.data.chapterReached;
    g.startNightShift();
    expect(g.wave, 11);
    expect(g.nightShift, isTrue);
    expect(g.storyExpansion, isFalse);
    expect(g.propField.location, Location.fastFoodRestaurant);
    g.debugStartAtWave(14);
    expect(g.propField.location, Location.gasStation);
    expect(g.data.chapterReached, before);
  });

  testWidgets('Night Shift stays locked until Wave 10 is beaten', (
    tester,
  ) async {
    final g = await game(tester);
    g.startNightShift();
    expect(g.state, isNot(GameState.playing));
  });

  testWidgets('Continue the Story: after the ending, Wave 11 is the Motel '
      '(and the bot plays the whole story: the Corporate twist, then the '
      'Mothership finale)', (tester) async {
    final g = await game(tester, save: {SaveManager.kChapterReached: 9});
    g.data.difficulty = Difficulty.casual;
    g.debugBot('skilled');
    g.startChapter(Chapter.showdown);
    expect(g.wave, 10);
    var sawMotel = false, sawMothership = false;
    for (var i = 0; i < 30 * 2600 && g.state != GameState.gameOver; i++) {
      g.update(1 / 30);
      if (g.wave == 11 && !g.nightShift) {
        sawMotel |= g.propField.location == Location.motel;
      }
      if (g.wave == 26 && !g.nightShift) {
        sawMothership |= g.propField.location == Location.mothership;
      }
      if (g.debugClears.contains(YeehawGame.storyFinale)) break;
    }
    expect(g.debugClears, contains(YeehawGame.finalWave));
    expect(sawMotel, isTrue);
    expect(
      g.debugClears,
      contains(YeehawGame.storyFinale),
      reason: 'a skilled player on Casual finishes the story',
    );
    expect(g.debugClears, contains(Chapter.twistWave));
    expect(sawMothership, isTrue, reason: 'the building took off with us');
    expect(g.ending, Ending.mothership);
    // Then on into Night Shift.
    expect(g.nightShift, isTrue);
  });

  testWidgets('each new place introduces exactly its own idea, on its first '
      'wave, and the intensity resets at every new place', (tester) async {
    final g = await game(tester, save: {SaveManager.kChapterReached: 10});
    g.startChapter(Chapter.motel);
    final intervals = <int, double>{};
    final speeds = <int, double>{};
    for (var w = 11; w <= 30; w++) {
      g.debugStartAtWave(w);
      intervals[w] = g.debugSpawnInterval;
      speeds[w] = g.debugSpeed;
    }
    for (final c in Chapter.values.where((c) => c.isExpansion)) {
      final s = c.startWave;
      if (c.isSecret) {
        // Aboard: two waves, then zero gravity arrives on its own easy
        // wave (the intensity steps back), then two more.
        expect(intervals[s + 1]!, lessThan(intervals[s]!));
        expect(intervals[s + 2]!, greaterThan(intervals[s + 1]!));
        expect(intervals[s + 3]!, lessThan(intervals[s + 2]!));
        expect(intervals[s + 4]!, lessThan(intervals[s + 3]!));
        expect(intervals[s]!, greaterThan(intervals[s - 1]!));
        expect(speeds[s]!, lessThan(speeds[s - 1]!));
        continue;
      }
      expect(intervals[s + 1]!, lessThan(intervals[s]!));
      expect(intervals[s + 2]!, lessThan(intervals[s + 1]!));
      expect(speeds[s + 2]!, greaterThan(speeds[s]!));
      if (s > 11) {
        expect(
          intervals[s]!,
          greaterThan(intervals[s - 1]!),
          reason: 'Chapter ${c.number} starts easier than the last ended',
        );
        expect(speeds[s]!, lessThan(speeds[s - 1]!));
      }
    }
    // Never faster than the original Wave 8.
    g.startRun();
    g.debugStartAtWave(8);
    final wave8 = g.debugSpeed;
    for (final v in speeds.values) {
      expect(v, lessThanOrEqualTo(wave8 + 1e-9));
    }
  });
}

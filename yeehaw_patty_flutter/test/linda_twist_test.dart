// The secret ending "Linda Was Corporate" (Wave 25) and the secret last
// place it leads to, Area 58: the Mothership (Waves 26-30). Nothing about
// either is shown before it is reached.
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/chapters.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/save_manager.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/voice_bank.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';
import 'package:yeehaw_patty/ui/chapters_overlay.dart';
import 'package:yeehaw_patty/ui/twist_ending_overlay.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<YeehawGame> game(
    WidgetTester tester, {
    Chapter reached = Chapter.corporate,
  }) async {
    SoundManager.enabled = false;
    SharedPreferences.setMockInitialValues({
      'yp.hasSeenIntro': true,
      'yp.hasCompletedTutorial': true,
      'yp.runsCompleted': 5,
      SaveManager.kChapterReached: reached.number,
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

  /// Plays [wave] (bosses beaten on sight) until it is cleared.
  void beat(YeehawGame g, int wave) {
    g.debugStartAtWave(wave);
    for (var t = 0.0; t < 180; t += 1 / 30) {
      g.lives = 3;
      if (g.state == GameState.gamble) g.answerSupersize(false);
      g.update(1 / 30);
      if (g.state == GameState.boss) g.debugDefeatBoss();
      if (g.state != GameState.boss) g.debugClearTargets();
      if (g.state == GameState.victory) return;
    }
  }

  Set<String> found(YeehawGame g) => g.data.save.handbookDiscoveries.toSet();

  testWidgets('Wave 25: the twist, its secret achievement, and on into '
      'Chapter 10 (saved as a checkpoint)', (tester) async {
    final g = await game(tester);
    g.startChapter(Chapter.corporate);
    expect(found(g), isNot(contains('award.linda_whole_time')));
    beat(g, 25);
    expect(g.state, GameState.victory);
    expect(g.ending, Ending.corporate);
    expect(found(g), contains('award.linda_whole_time'));
    expect(g.data.endingsSeen, contains('corporate'));
    expect(TwistEndingOverlay.plays(g.ending), isTrue);

    g.continueStory();
    expect(g.wave, 26);
    expect(g.nightShift, isFalse);
    expect(g.propField.location, Location.mothership);
    expect(g.data.chapterReached, Chapter.mothership);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('Wave 30: the Final Pickle breaks the big tank, and its clear '
      'is the real ending', (tester) async {
    final g = await game(tester, reached: Chapter.mothership);
    g.startChapter(Chapter.mothership);
    g.debugStartAtWave(30);
    expect(g.debugBackdrop, 'bg_mothership');
    var breached = false;
    for (var t = 0.0; t < 120 && g.state != GameState.boss; t += 1 / 30) {
      g.lives = 3;
      g.update(1 / 30);
      g.debugClearTargets();
      breached |= g.debugBackdrop == 'bg_mothership_breach';
    }
    expect(g.state, GameState.boss);
    expect(breached || g.debugBackdrop == 'bg_mothership_breach', isTrue);
    beat(g, 30);
    expect(g.ending, Ending.mothership);
    expect(found(g), contains('award.chapter_mothership'));
    expect(g.data.unlockedOutfits, contains(Outfit.zeroGDeputy));
    expect(g.data.accessoryEarned(AlienAccessory.fishbowl), isTrue);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('zero gravity (Wave 28): burgers drift on a steady, '
      'readable loop', (tester) async {
    final g = await game(tester, reached: Chapter.mothership);
    g.startChapter(Chapter.mothership);
    g.debugStartAtWave(28);
    var floaters = 0;
    for (var t = 0.0; t < 40; t += 1 / 30) {
      g.lives = 3;
      g.update(1 / 30);
      floaters += g.targets.where((t) => t.zeroG && !t.dead).length;
      for (final t in g.targets) {
        expect(t.x, inInclusiveRange(-200, 590), reason: 'stays on screen');
      }
    }
    expect(floaters, greaterThan(0));
    await tester.pump(const Duration(seconds: 10));
  });

  group('kept secret until reached', () {
    testWidgets('the road map shows no Chapter 10 before the twist', (
      tester,
    ) async {
      final g = await game(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ChaptersOverlay(game: g)),
        ),
      );
      expect(find.textContaining('MOTHERSHIP'), findsNothing);
      expect(find.textContaining('58'), findsNothing);
      await tester.pumpWidget(const SizedBox());

      final after = await game(tester, reached: Chapter.mothership);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ChaptersOverlay(game: after)),
        ),
      );
      expect(find.textContaining('MOTHERSHIP'), findsWidgets);
    });

    test("the secret chapter's rewards are marked secret", () {
      expect(Outfit.zeroGDeputy.secret, isTrue);
      expect(Outfit.corporateExecutive.secret, isFalse);
      expect(AlienAccessory.fishbowl.earnedBy, Chapter.mothership);
      expect(Chapter.mothership.isSecret, isTrue);
    });
  });

  group('the cutscenes', () {
    test('every cutscene line is recorded (one voice at a time)', () {
      final missing = [
        for (final scene in ['corporate', 'mothership', 'credits'])
          for (final l in YeehawGame.cutsceneLines(scene))
            if (!voiceLines.containsKey(
              '${l.speaker.name}|${l.text.toLowerCase()}',
            ))
              l.text,
      ];
      expect(missing, isEmpty);
      // The lines the ending must have.
      final all = [
        for (final s in ['corporate', 'mothership', 'credits'])
          ...YeehawGame.cutsceneLines(s).map((l) => l.text),
      ];
      expect(all, contains("YOU'RE ALL GETTING WRITTEN UP."));
      expect(all, contains('I KNEW accounting was corrupt.'));
      expect(all, contains("So we've been making it worse? Fantastic."));
      expect(all, contains("You've got to be kidding me."));
    });

    for (final e in [Ending.corporate, Ending.mothership]) {
      testWidgets('${e.title}: plays through to its buttons, captions '
          'one line at a time', (tester) async {
        final g = await game(tester, reached: Chapter.mothership);
        g.ending = e;
        tester.view.physicalSize = const Size(780, 1688);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: TwistEndingOverlay(game: g)),
          ),
        );
        var captions = 0;
        for (var i = 0; i < 160; i++) {
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.takeException(), isNull);
          final shown = find.textContaining(
            RegExp(r'^(PATTY|ALVIE|LINDA)  '),
            findRichText: true,
          );
          expect(shown.evaluate().length, lessThanOrEqualTo(1));
          captions += shown.evaluate().length;
        }
        expect(captions, greaterThan(0));
        if (e == Ending.corporate) {
          expect(find.text('FOLLOW THAT BUILDING'), findsOneWidget);
          expect(find.text('LINDA WAS\nCORPORATE'), findsOneWidget);
        } else {
          expect(find.text('FOLLOW THAT BUILDING'), findsNothing);
          expect(find.text('THE FINAL\nPICKLE'), findsOneWidget);
        }
        expect(find.text('CASH OUT'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });

      testWidgets('${e.title}: one tap skips to the buttons', (tester) async {
        final g = await game(tester, reached: Chapter.mothership);
        g.ending = e;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: TwistEndingOverlay(game: g)),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(find.byType(TwistEndingOverlay));
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('NIGHT SHIFT'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 70));
      });
    }
  });
}

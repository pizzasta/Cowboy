// The Story Director: story moments wait for a lull (never forever), the
// line thins out while they play, and watching one never costs a hat.
//
// Wave 1's Linda / UFO story is tested the way people play: a brand-new
// player, the normal start (no demo), the human-like bot at three skill
// levels on every difficulty.
import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/story_director.dart';
import 'package:yeehaw_patty/game/tiny_aliens.dart';
import 'package:yeehaw_patty/game/tuning.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('when a moment may begin', () {
    const quiet = StoryMoment(enemies: 1, cap: 6, spawnPressure: 0.4);
    const swarm = StoryMoment(
      enemies: 6,
      cap: 6,
      spawnPressure: 1,
      shotHeat: 6,
    );

    test('a quiet road: yes', () {
      expect(StoryDirector.mayBegin(quiet, StoryWeight.essential), isTrue);
      expect(StoryDirector.mayBegin(quiet, StoryWeight.flavor), isTrue);
    });

    test('a swarm: not yet, but an important moment never waits forever', () {
      expect(StoryDirector.mayBegin(swarm, StoryWeight.essential), isFalse);
      expect(StoryDirector.mayBegin(swarm, StoryWeight.major), isFalse);
      var waited = 0.0;
      while (!StoryDirector.mayBegin(
        swarm,
        StoryWeight.essential,
        waited: waited,
      )) {
        waited += 0.1;
      }
      expect(waited, lessThan(12));
      // Flavor is fine to skip: it never forces its way in.
      expect(
        StoryDirector.mayBegin(swarm, StoryWeight.flavor, waited: 999),
        isFalse,
      );
    });

    test('never on top of a boss, a hazard, the Fever Dream or a banner', () {
      for (final m in const [
        StoryMoment(boss: true),
        StoryMoment(hazard: true),
        StoryMoment(fever: true),
        StoryMoment(announcing: true),
      ]) {
        expect(
          StoryDirector.mayBegin(m, StoryWeight.essential, waited: 999),
          isFalse,
        );
      }
    });

    test('nobody is talked over (a few seconds of patience)', () {
      const talking = StoryMoment(talking: true);
      expect(StoryDirector.mayBegin(talking, StoryWeight.essential), isFalse);
      expect(
        StoryDirector.mayBegin(talking, StoryWeight.essential, waited: 5),
        isTrue,
      );
    });

    test('a big reveal asks for a calmer road than a scene', () {
      const middling = StoryMoment(enemies: 3, cap: 6, spawnPressure: 0.6);
      expect(StoryDirector.mayBegin(middling, StoryWeight.essential), isTrue);
      expect(StoryDirector.mayBegin(middling, StoryWeight.major), isFalse);
    });

    test('pacing: thinner while it builds, a trickle at the punchline', () {
      expect(StoryDirector.spawnPace(StoryStage.none), 1);
      expect(
        StoryDirector.spawnPace(StoryStage.buildup),
        greaterThan(StoryDirector.spawnPace(StoryStage.payoff)),
      );
      expect(StoryDirector.spawnPace(StoryStage.payoff), greaterThan(0));
      expect(StoryDirector.protects(StoryStage.payoff), isTrue);
      expect(StoryDirector.protects(StoryStage.buildup), isFalse);
    });
  });

  group('Wave 1, step by step', () {
    test('settle, walk in, look around, line, turn back, chew, UFO', () {
      final w = LindaWander(WanderPlan.first);
      const m = StoryMoment(enemies: 1, spawnPressure: 0.3);
      var x = -0.1, clock = 0.0;
      final seen = <WanderCue>[];
      final phases = <WanderPhase>[w.phase];
      for (var i = 0; i < 30 * 40 && !w.finished; i++) {
        const dt = 1 / 30;
        clock += dt;
        final walking =
            w.phase == WanderPhase.enter || w.phase == WanderPhase.turnBack;
        if (walking) x += (w.phase == WanderPhase.enter ? 1 : -1) * 0.09 * dt;
        final cues = w.update(
          dt,
          m,
          clock: clock,
          lindaX: x,
          launched: seen.contains(WanderCue.launch),
          showing: seen.contains(WanderCue.launch) && w.t < 8,
        );
        seen.addAll(cues);
        if (cues.contains(WanderCue.say)) w.lineSaid = true;
        if (phases.last != w.phase) phases.add(w.phase);
        if (w.phase == WanderPhase.enter && phases.length == 2) {
          expect(clock, greaterThanOrEqualTo(5), reason: 'normal play first');
        }
      }
      expect(phases, [
        WanderPhase.settle,
        WanderPhase.enter,
        WanderPhase.lookAround,
        WanderPhase.turnBack,
        WanderPhase.idle,
        WanderPhase.ufo,
        WanderPhase.show,
        WanderPhase.done,
      ]);
      expect(
        seen.where((c) => c == WanderCue.say),
        hasLength(1),
        reason: 'one line, no more',
      );
      expect(
        seen.indexOf(WanderCue.lookRight),
        lessThan(seen.indexOf(WanderCue.say)),
      );
    });

    test('a "watch this" sound right before the line goes quiet, then the '
        'line picks back up as the aliens walk off', () {
      final w = LindaWander(WanderPlan.first);
      const m = StoryMoment(enemies: 1, spawnPressure: 0.3);
      var x = -0.1, clock = 0.0;
      final seen = <WanderCue>[];
      StoryStage? stageAtHush;
      for (var i = 0; i < 30 * 40 && w.phase != WanderPhase.show; i++) {
        const dt = 1 / 30;
        clock += dt;
        if (w.phase == WanderPhase.enter) x += 0.09 * dt;
        if (w.phase == WanderPhase.turnBack) x -= 0.09 * dt;
        final before = w.stage;
        final cues = w.update(
          dt,
          m,
          clock: clock,
          lindaX: x,
          launched: seen.contains(WanderCue.launch),
          showing: true,
        );
        if (cues.contains(WanderCue.hush)) stageAtHush = before;
        seen.addAll(cues);
        if (cues.contains(WanderCue.say)) w.lineSaid = true;
      }
      expect(seen.where((c) => c == WanderCue.hush), hasLength(1));
      expect(
        seen.indexOf(WanderCue.hush),
        lessThan(seen.indexOf(WanderCue.launch)),
      );
      expect(stageAtHush, StoryStage.buildup, reason: 'just before the hush');
      expect(w.stage, StoryStage.payoff);
      expect(StoryDirector.protects(w.stage), isTrue);
      w.winding = true;
      expect(w.stage, StoryStage.resolve);
      expect(StoryDirector.protects(w.stage), isFalse);
      expect(
        StoryDirector.spawnPace(w.stage),
        greaterThan(StoryDirector.spawnPace(StoryStage.payoff)),
      );
    });

    test('a busy floor never costs her the line: she keeps asking on the '
        'way back, and the saucer waits for it', () {
      final w = LindaWander(WanderPlan.first);
      const m = StoryMoment(enemies: 1, spawnPressure: 0.3);
      var x = -0.1, clock = 0.0;
      final seen = <WanderCue>[];
      double? saidAt, launchAt;
      for (var i = 0; i < 30 * 60 && launchAt == null; i++) {
        const dt = 1 / 30;
        clock += dt;
        if (w.phase == WanderPhase.enter) x += 0.09 * dt;
        if (w.phase == WanderPhase.turnBack) x -= 0.09 * dt;
        final cues = w.update(
          dt,
          m,
          clock: clock,
          lindaX: x,
          launched: seen.contains(WanderCue.launch),
          showing: true,
        );
        seen.addAll(cues);
        // Alvie and Patty hog the floor until she's back by the edge.
        if (cues.contains(WanderCue.say) &&
            w.phase == WanderPhase.idle &&
            saidAt == null) {
          w.lineSaid = true;
          saidAt = clock;
        }
        if (cues.contains(WanderCue.launch)) launchAt ??= clock;
      }
      expect(saidAt, isNotNull, reason: 'she still got it in');
      expect(launchAt, isNotNull);
      expect(launchAt!, greaterThan(saidAt!), reason: 'line before saucer');
      expect(w.sayWaited, greaterThan(Tuning.lindaLinePatience));
    });

    test('later shifts vary when she comes, where she stops, and what she '
        'says (always from the open side, never into the stand)', () {
      final rng = math.Random(7);
      final plans = [
        for (var i = 0; i < 20; i++)
          WanderPlan.encore(rng, LindaEncounter.openers),
      ];
      // The Drive-Thru stand fills the right of the field.
      expect(plans.every((p) => p.fromLeft), isTrue);
      expect(plans.every((p) => p.stopAt <= 0.42), isTrue);
      expect(
        plans.map((p) => p.stopAt.toStringAsFixed(2)).toSet().length,
        greaterThan(5),
      );
      expect(
        plans.map((p) => p.settle.toStringAsFixed(1)).toSet().length,
        greaterThan(5),
      );
      expect(plans.map((p) => p.line).toSet().length, greaterThan(2));
      expect(
        plans.every((p) => p.line != null),
        isTrue,
        reason: 'she always says something before the saucer',
      );
      for (final p in plans) {
        expect(p.settle, greaterThanOrEqualTo(5));
        expect(p.noticeFor, greaterThanOrEqualTo(8));
      }
    });
  });

  Future<YeehawGame> newPlayer(
    WidgetTester tester,
    Difficulty d,
    String skill,
  ) async {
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
      ]) {
        g.overlays.addEntry(name, (_, _) => const SizedBox());
      }
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      await g.art.load(g.images, manifest.listAssets());
    });
    g.data.difficulty = d;
    g.onGameResize(Vector2(390, 844));
    g.debugBot(skill);
    return g;
  }

  for (final d in Difficulty.values) {
    for (final skill in const ['beginner', 'human', 'skilled']) {
      testWidgets('${d.label}, $skill player: a brand-new player sees the '
          'whole Wave 1 story, in order, in Wave 1', (tester) async {
        for (var player = 0; player < 3; player++) {
          final g = await newPlayer(tester, d, skill);
          g.startRun();
          final w = g.debugWander;
          expect(w, isNotNull, reason: 'the story is due on run one');
          expect(w!.plan, same(WanderPlan.first));
          double? enteredAt, launchedAt, doneAt;
          var lindaSeenFor = 0.0, saidLine = false, tripped = false;
          var hatsLostWatching = 0, overlaps = 0, maxBurgers = 0;
          var empty = 0.0, longestEmpty = 0.0;
          var lastLives = g.lives;
          for (var t = 0.0; t < 120 && g.wave == 1 && g.inRun; t += 1 / 30) {
            g.update(1 / 30);
            if (enteredAt == null && w.phase.index >= WanderPhase.enter.index) {
              enteredAt = g.waveClock;
            }
            if (g.linda.visible && launchedAt == null) lindaSeenFor += 1 / 30;
            if (g.linda.line == WanderPlan.first.line) saidLine = true;
            if (launchedAt == null && g.lindaShow) launchedAt = g.waveClock;
            // Watching: the saucer and the tumble. Once the aliens are up
            // and walking off (resolve), the line is back on.
            final watching =
                (w.phase == WanderPhase.ufo || g.lindaShow) &&
                g.debugStoryStage != StoryStage.resolve;
            if (g.lives < lastLives && watching) hatsLostWatching++;
            lastLives = g.lives;
            if (watching) {
              final burgers = g.targets
                  .where((x) => !x.dead && x.kind.isBurger)
                  .length;
              maxBurgers = math.max(maxBurgers, burgers);
              if (g.machineActive || g.clogged || g.isFever) overlaps++;
            }
            final p = g.aliens;
            if (p != null && p.aliens.any((a) => a.pose == AlienPose.tripped)) {
              tripped = true;
            }
            if (w.finished && doneAt == null) doneAt = g.waveClock;
            // No long stretch with nothing at all on the road.
            // (The story on screen counts: that's the point of it.)
            final any =
                g.targets.any((x) => !x.dead) || g.linda.visible || g.lindaShow;
            empty = any ? 0 : empty + 1 / 30;
            longestEmpty = math.max(longestEmpty, empty);
          }
          final why = '${d.label} $skill #$player';
          expect(enteredAt, isNotNull, reason: '$why: Linda wandered on');
          expect(enteredAt!, greaterThanOrEqualTo(5), reason: why);
          expect(launchedAt, isNotNull, reason: '$why: the UFO came');
          expect(
            launchedAt! - enteredAt,
            greaterThanOrEqualTo(8),
            reason: '$why: time to notice her first',
          );
          expect(lindaSeenFor, greaterThanOrEqualTo(8), reason: why);
          expect(saidLine, isTrue, reason: '$why: her line');
          expect(tripped, isTrue, reason: '$why: the last alien tripped');
          expect(doneAt, isNotNull, reason: '$why: finished inside Wave 1');
          expect(g.aliensKnown, isTrue, reason: why);
          expect(hatsLostWatching, 0, reason: '$why: no hat lost watching');
          expect(overlaps, 0, reason: '$why: no hazard over the story');
          expect(
            maxBurgers,
            lessThanOrEqualTo(3),
            reason: '$why: a quiet road',
          );
          expect(longestEmpty, lessThan(7), reason: '$why: no long dead air');
        }
      });
    }
  }

  testWidgets('if her line is cut off the moment it appears, she says it '
      'again before the saucer', (tester) async {
    final g = await newPlayer(tester, Difficulty.classic, 'human');
    g.startRun();
    final w = g.debugWander!;
    final line = w.plan.line!;
    var shown = 0, wiped = false;
    var beforeUfo = 0;
    for (var t = 0.0; t < 120 && g.wave == 1 && !g.lindaShow; t += 1 / 30) {
      final had = g.linda.line == line;
      g.update(1 / 30);
      if (!had && g.linda.line == line) {
        shown++;
        if (!g.lindaShow) beforeUfo++;
        if (!wiped) {
          // Somebody's scene line takes the floor right away.
          wiped = true;
          g.linda
            ..line = null
            ..lineT = 0;
        }
      }
    }
    expect(wiped, isTrue);
    expect(shown, greaterThanOrEqualTo(2), reason: 'she tried again');
    expect(beforeUfo, greaterThanOrEqualTo(2), reason: 'before the saucer');
    expect(g.lindaShow, isTrue, reason: 'and the saucer still came');
  });

  testWidgets('afterwards: every shift retells the walk-on, told differently', (
    tester,
  ) async {
    final g = await newPlayer(tester, Difficulty.classic, 'human');
    g.startRun();
    for (var t = 0.0; t < 120 && g.wave == 1 && g.inRun; t += 1 / 30) {
      g.update(1 / 30);
    }
    expect(g.aliensKnown, isTrue);
    var stories = 0;
    for (var run = 0; run < 40; run++) {
      g.startRun();
      if (g.debugWander != null) {
        stories++;
        expect(
          g.debugWander!.plan,
          isNot(same(WanderPlan.first)),
          reason: 'an encore is told differently',
        );
      }
    }
    expect(stories, 40, reason: 'the UFO comes to every first level');
  });
}

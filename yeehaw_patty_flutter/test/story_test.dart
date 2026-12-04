// Linda and the aliens as one story across the shift, and the conversation
// rules that keep Alvie, Patty and Linda from talking over each other.
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/alien_scenes.dart';
import 'package:yeehaw_patty/game/banter.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/tiny_aliens.dart';
import 'package:yeehaw_patty/game/voice_director.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';

/// The voice channel, on the game's clock. Counts voices cut off mid-line,
/// except by Alvie's reaction to a shot ("Really? A salad?"), which takes
/// the floor on purpose (see YeehawGame._takeTheFloor).
class _Ears implements VoiceOutput {
  double now = 0, endsAt = 0;
  String? playing;
  int lines = 0;
  final cuts = <String>[];
  String? _stopped;
  double _stoppedAt = -1;

  int get cutOff => cuts.length;

  @override
  void playVoice(String file, Duration length) {
    final reaction = file.startsWith('vo_alvie_');
    if (playing != null && now < endsAt - 0.05 && !reaction) {
      cuts.add('$playing cut by $file at ${now.toStringAsFixed(2)}');
    }
    if (_stopped != null && now - _stoppedAt > 0.1) {
      cuts.add('$_stopped stopped at ${_stoppedAt.toStringAsFixed(2)}');
    }
    if (_stopped != null && !reaction && now - _stoppedAt <= 0.1) {
      cuts.add('$_stopped stopped for $file');
    }
    _stopped = null;
    playing = file;
    endsAt = now + length.inMilliseconds / 1000;
    lines++;
  }

  @override
  void stopVoice() {
    if (playing != null && now < endsAt - 0.05) {
      _stopped = playing;
      _stoppedAt = now;
    }
    playing = null;
  }

  /// A cut-off nobody followed up on by the end.
  void finish() {
    if (_stopped != null && now - _stoppedAt > 0.1) {
      cuts.add('$_stopped stopped at ${_stoppedAt.toStringAsFixed(2)}');
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<YeehawGame> game(
    WidgetTester tester, {
    bool aliensKnown = true,
    int runs = 3,
  }) async {
    SoundManager.enabled = false;
    SharedPreferences.setMockInitialValues({
      'yp.hasSeenIntro': true,
      'yp.hasCompletedTutorial': true,
      'yp.runsCompleted': runs,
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

  /// Who has a speech bubble up right now.
  List<String> talking(YeehawGame g) => [
    if (g.alvieSays.value != null) 'alvie',
    if (g.pattySays != null) 'patty',
    if (g.linda.visible && g.linda.line != null) 'linda',
  ];

  group('the conversation', () {
    test('one speaker at a time, in order, with a pause between', () {
      final b = Banter();
      b.exchange([
        BanterLine(Speaker.patty, 'Linda, you are a ten.'),
        BanterLine(Speaker.alvie, "I'm not even gonna acknowledge that."),
      ]);
      final started = <(double, Speaker)>[];
      var t = 0.0;
      for (; t < 12; t += 1 / 30) {
        final l = b.update(1 / 30);
        if (l != null) started.add((t, l.speaker));
      }
      expect(started.map((e) => e.$2), [Speaker.patty, Speaker.alvie]);
      final first = BanterLine(Speaker.patty, 'Linda, you are a ten.');
      // Alvie waits for Patty to finish, then a beat for the comeback.
      expect(started[1].$1 - started[0].$1, greaterThan(first.duration + 0.5));
    });

    test('a line that waits too long takes its whole exchange with it', () {
      final b = Banter();
      b.exchange([
        BanterLine(Speaker.patty, 'Setup.', patience: 1),
        BanterLine(Speaker.alvie, 'Punchline.', patience: 30),
      ]);
      // Busy fight: chatter and story wait...
      for (var t = 0.0; t < 2; t += 1 / 30) {
        expect(b.update(1 / 30, intensity: 2), isNull);
      }
      // ...and once it's calm, the punchline doesn't play on its own.
      for (var t = 0.0; t < 5; t += 1 / 30) {
        expect(b.update(1 / 30), isNull);
      }
      expect(b.idle, isTrue);
    });

    test('warnings get through a busy fight', () {
      final b = Banter();
      b.say(
        BanterLine(Speaker.alvie, 'Duck.', priority: BanterPriority.warning),
      );
      expect(b.update(1 / 30, intensity: 2)?.text, 'Duck.');
    });
  });

  group('the three aliens', () {
    test('are always the same three: leader, eager, nervous', () {
      final p = AlienParade(
        hatchX: 100,
        hatchY: 0,
        groundY: 300,
        screenW: 390,
        height: 40,
      );
      expect(p.aliens.map((a) => a.role), AlienRole.values);
    });

    test('the gas pump: arrive, climb, spray, topple, leave', () {
      final s = AlienScene.gasPump(screenW: 390, groundY: 400, height: 40);
      final cues = <String>[];
      var sprayed = false, stacked = false;
      for (var t = 0.0; t < 30 && !s.done; t += 1 / 30) {
        cues.addAll(s.update(1 / 30));
        sprayed |= s.spray > 0.5;
        stacked |= s.aliens[0].y < 400 - 20 && s.nozzleHeld;
      }
      expect(s.done, isTrue);
      expect(sprayed, isTrue);
      expect(stacked, isTrue, reason: 'the leader climbs on the eager one');
      expect(
        cues,
        containsAllInOrder([
          AlienScene.cueConfer,
          AlienScene.cueHop,
          AlienScene.cueClank,
          AlienScene.cueSpray,
          AlienScene.cueThud,
          AlienScene.cueWrapUp,
        ]),
      );
    });

    test('the livestock show: three scorecards, one quietly corrected', () {
      final s = AlienScene.judging(screenW: 390, groundY: 400, height: 40);
      final shown = <String>{};
      for (var t = 0.0; t < 30 && !s.done; t += 1 / 30) {
        s.update(1 / 30);
        for (final a in s.aliens) {
          if (a.card != null && a.cardUp > 0.9) shown.add(a.card!);
        }
        if (s.t > 11 && s.t < 12.5) {
          expect(
            s.aliens.every((a) => a.card == '10' || a.card == s.leaderScore),
            isTrue,
          );
        }
      }
      expect(s.done, isTrue);
      expect(shown, containsAll(['10', s.leaderScore, s.lowScore]));
    });
  });

  group('across the shift', () {
    testWidgets('the UFO only ever comes to the first level', (tester) async {
      final g = await game(tester, aliensKnown: false, runs: 1);
      g.debugStartAtWave(5); // the gas station
      var ufo = false;
      for (var t = 0.0; t < 200; t += 1 / 30) {
        g.lives = 3;
        if (g.wave != 5 && g.wave != 6) g.debugStartAtWave(5);
        if (!g.linda.visible) g.linda.wait = 0;
        g.update(1 / 30);
        ufo |= g.lindaShow;
      }
      expect(ufo, isFalse);
    });

    /// Plays from the start of a shift through the Drive-Thru, clearing
    /// burgers like a player would; the wave in which the UFO came, if it did.
    Future<int?> ufoWave(YeehawGame g) async {
      g.startRun();
      for (var t = 0.0; t < 200 && g.wave <= 3; t += 1 / 30) {
        g.lives = 3;
        g.targets.removeWhere((x) => !identical(x, g.boss));
        g.machine = null;
        g.boss?.hp = 0;
        if (g.state == GameState.gamble) g.answerSupersize(false);
        g.update(1 / 30);
        if (g.lindaShow) return g.wave;
      }
      return null;
    }

    testWidgets("the story's first chapter: Linda is taken in Wave 1", (
      tester,
    ) async {
      final g = await game(tester, aliensKnown: false, runs: 1);
      expect(g.aliensKnown, isFalse);
      expect(await ufoWave(g), 1, reason: 'the second shift, in Wave 1');
      for (var t = 0.0; t < 60 && g.aliens == null; t += 1 / 30) {
        g.lives = 3;
        g.update(1 / 30);
      }
      expect(g.aliensKnown, isTrue, reason: 'and the story carries on');
    });

    testWidgets('after the story, the abduction is a rare Wave 1 encore', (
      tester,
    ) async {
      var encores = 0;
      const shifts = 60;
      for (var i = 0; i < shifts; i++) {
        final g = await game(tester, runs: 5);
        expect(g.aliensKnown, isTrue);
        final w = await ufoWave(g);
        if (w != null) {
          expect(w, 1, reason: 'only ever in Wave 1');
          encores++;
        }
      }
      // About one shift in six: rare, but it does come back.
      expect(encores, greaterThan(0));
      expect(encores, lessThan(shifts ~/ 2));
    });

    testWidgets('the gas station scene plays behind the fight, and nobody '
        'talks over anybody', (tester) async {
      final g = await game(tester);
      final ears = _Ears();
      g.voice = VoiceDirector(ears);
      g.debugStartAtWave(4);
      AlienScene? seen;
      double? speed, interval;
      var sceneWave = 0;
      var maxTalking = 0;
      final said = <String>[];
      // Three waves at the gas station: the scene picks a quiet start in one.
      for (var t = 0.0; t < 120; t += 1 / 30) {
        g.lives = 3;
        if (g.state == GameState.gamble) g.answerSupersize(false);
        if (g.wave > 6) g.debugStartAtWave(4);
        // The wave's own pace, from the moment the scene starts.
        final before = (g.debugSpeed, g.debugSpawnInterval);
        ears.now += 1 / 30;
        g.update(1 / 30);
        if (seen == null && g.alienScene != null) {
          (speed, interval) = before;
          sceneWave = g.wave;
        }
        seen ??= g.alienScene;
        final now = talking(g);
        if (now.length > maxTalking) maxTalking = now.length;
        final line = g.banter.current;
        if (g.alienScene != null &&
            line != null &&
            (said.isEmpty || said.last != line.text)) {
          said.add(line.text);
        }
        // (It may run on into the break after its wave: that's quiet time.)
        if (g.alienScene != null && g.wave == sceneWave) {
          expect(g.debugSpeed, speed);
          expect(g.debugSpawnInterval, interval);
        }
        if (seen != null && g.alienScene == null) break;
      }
      expect(seen, isNotNull, reason: 'the aliens turned up at the pump');
      expect(seen!.kind, AlienSceneKind.gasPump);
      expect(seen.done, isTrue);
      expect(said, isNotEmpty, reason: 'somebody had something to say');
      expect(maxTalking, lessThanOrEqualTo(1));
      // Everyone was heard, one at a time, and nobody was talked over.
      ears.finish();
      expect(ears.lines, greaterThan(0));
      expect(ears.cutOff, 0, reason: ears.cuts.join('; '));
    });

    testWidgets('each fair scene comes once: the livestock show by day, '
        'glow sticks after hours', (tester) async {
      final g = await game(tester);
      g.debugStartAtWave(8);
      final scenes = <AlienSceneKind, int>{};
      AlienScene? last;
      // Round and round the fair (Waves 7-9) for a good while.
      for (var t = 0.0; t < 240; t += 1 / 30) {
        g.lives = 3;
        // Nobody plays here, so an ice cream machine or a ranch splat
        // would stay all wave and hold the scene off; a player clears them.
        g.machine = null;
        g.ranchGlobs.clear();
        if (g.state == GameState.gamble) g.answerSupersize(false);
        g.update(1 / 30);
        final s = g.alienScene;
        if (s != null && !identical(s, last)) {
          scenes[s.kind] = (scenes[s.kind] ?? 0) + 1;
          // The livestock show is a daytime thing; Wave 9 is after hours.
          expect(
            s.kind,
            g.wave == 9 ? AlienSceneKind.glowParty : AlienSceneKind.judging,
          );
        }
        last = g.alienScene;
        if (g.wave > 9) g.debugStartAtWave(7);
      }
      expect(scenes[AlienSceneKind.judging], 1);
      // Each plays exactly once: a scene due in its wave has the stage.
      expect(scenes[AlienSceneKind.glowParty], 1);
    });

    testWidgets('moving on to the gas station sends a postcard, between '
        'waves', (tester) async {
      final g = await game(tester);
      g.debugStartAtWave(3);
      String? card;
      for (var t = 0.0; t < 120 && g.wave == 3; t += 1 / 30) {
        g.lives = 3;
        g.targets.removeWhere((x) => !identical(x, g.boss));
        g.machine = null; // stripped with the road
        g.boss?.hp = 0;
        if (g.state == GameState.gamble) g.answerSupersize(false);
        g.update(1 / 30);
        if (g.postcard != null) {
          card ??= g.postcard;
          expect(g.wavePart, WavePart.cleared, reason: 'only in the quiet');
        }
      }
      expect(card, 'story_gas_station');
      expect(g.wave, 4);
    });

    testWidgets('clearing Wave 10 has a curtain call before the ending', (
      tester,
    ) async {
      final g = await game(tester);
      g.debugStartAtWave(10);
      var outro = false, curtain = false;
      for (var t = 0.0; t < 240 && g.state != GameState.victory; t += 1 / 30) {
        g.lives = 3;
        // Win the wave fast: clear the road and finish the boss.
        g.targets.removeWhere((x) => !identical(x, g.boss));
        g.machine = null; // stripped with the road
        g.boss?.hp = 0;
        g.update(1 / 30);
        outro |= g.inOutro;
        curtain |= g.alienScene?.kind == AlienSceneKind.curtainCall;
      }
      expect(g.state, GameState.victory);
      expect(outro, isTrue);
      expect(curtain, isTrue);
    });
  });
}

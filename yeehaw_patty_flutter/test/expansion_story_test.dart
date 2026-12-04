// The extended story (Chapters 5-10): each new place opens with its postcard,
// every story wave has its short conversation in a quiet moment, Alvie's
// signature line is said at every place, and nobody talks over anybody.
import 'dart:io';

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/chapters.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/save_manager.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/targets.dart';
import 'package:yeehaw_patty/game/voice_bank.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<YeehawGame> game(WidgetTester tester) async {
    SoundManager.enabled = false;
    SharedPreferences.setMockInitialValues({
      'yp.hasSeenIntro': true,
      'yp.hasCompletedTutorial': true,
      'yp.runsCompleted': 5,
      SaveManager.kChapterReached: Chapter.mothership.number,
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

  List<String> talking(YeehawGame g) => [
    if (g.alvieSays.value != null) 'alvie',
    if (g.pattySays != null) 'patty',
    if (g.linda.visible && g.linda.line != null) 'linda',
  ];

  const signature = {
    Location.motel: "I've seen better accommodations behind a dumpster.",
    Location.grocery: 'Attention shoppers. Management has given up.',
    Location.area57: 'Of course Linda has government clearance.',
    Location.factory: 'This explains the employee turnover.',
    Location.corporate: "I've reviewed my compensation. We need to talk.",
  };

  for (final c in Chapter.values.where((c) => c.isExpansion)) {
    testWidgets('Chapter ${c.number} (${c.location.title}): the postcard, '
        'a conversation every wave, one voice at a time', (tester) async {
      final g = await game(tester);
      g.startChapter(c);
      expect(g.wave, c.startWave);
      String? card;
      final said = <int, List<String>>{};
      var most = 0;
      for (var w = c.startWave; w <= c.endWave; w++) {
        if (g.wave != w) g.debugStartAtWave(w);
        // Up to a minute and a half per wave; the player never runs out of
        // hats, and burgers that get too close are cleared away.
        for (var t = 0.0; t < 90; t += 1 / 30) {
          g.lives = 3;
          if (g.state == GameState.gamble) g.answerSupersize(false);
          g.update(1 / 30);
          card ??= g.postcard;
          if (g.postcard != null) g.debugClearTargets();
          final now = talking(g);
          if (now.length > most) most = now.length;
          final line = g.banter.current;
          final heard = said.putIfAbsent(g.wave, () => []);
          if (line != null && (heard.isEmpty || heard.last != line.text)) {
            heard.add(line.text);
          }
          if (g.wave != w || g.state == GameState.gameOver) break;
          if ((said[w] ?? const []).isNotEmpty && g.banter.idle) break;
          // A quiet moment comes when the player keeps up.
          if (t > 8) g.debugClearTargets();
        }
        expect(said[w], isNotEmpty, reason: 'Wave $w has its conversation');
        expect(g.wave, w, reason: 'the conversation came during Wave $w');
      }
      expect(card, isNotNull, reason: 'the chapter opened with its postcard');
      expect(card, startsWith('story_'));
      // (The secret Mothership's big line is in its ending.)
      if (signature[c.location] case final line?) {
        expect(
          said.values.expand((x) => x),
          contains(line),
          reason: "Alvie's line at ${c.location.title}",
        );
      }
      expect(most, lessThanOrEqualTo(1), reason: 'nobody talks over anybody');
    });
  }

  testWidgets('a boss wave too busy for a quiet moment still has its whole '
      'conversation before the boss arrives', (tester) async {
    final g = await game(tester);
    g.startChapter(Chapter.motel);
    g.debugStartAtWave(13);
    final heard = <String>[];
    var bossAt = -1;
    for (var t = 0.0; t < 150; t += 1 / 30) {
      g.lives = 3;
      if (g.state == GameState.gamble) g.answerSupersize(false);
      // Never quiet during the regular part: the beat can only fall back.
      if (g.wavePart == WavePart.regular && g.postcard == null) {
        while (g.targets.where((x) => !x.dead).length < 6) {
          g.debugPlace(TargetKind.classic, const Offset(200, 300));
        }
      } else {
        g.debugClearTargets();
      }
      g.update(1 / 30);
      final line = g.banter.current?.text;
      if (line != null && (heard.isEmpty || heard.last != line)) {
        heard.add(line);
      }
      if (g.state == GameState.boss) {
        bossAt = heard.length;
        break;
      }
    }
    expect(bossAt, greaterThanOrEqualTo(0), reason: 'the boss came');
    expect(
      heard,
      containsAll([
        'Is the little one stuck in the pool floatie?',
        "Leave him. He's thriving.",
      ]),
      reason: 'the conversation was heard before the boss',
    );
    expect(g.banter.idle, isTrue, reason: 'and it had finished');
    await tester.pump(const Duration(seconds: 10));
  });

  test('every extended-story line has its recorded voice', () {
    final missing = [
      for (final line in signature.values)
        if (!voiceLines.containsKey('alvie|${line.toLowerCase()}')) line,
    ];
    expect(missing, isEmpty);
  });

  test('each new place has its own music and ambience on disk', () {
    for (final l in Location.values.where((l) => l.isExpansion)) {
      final name = l.backdrop.substring(3); // bg_motel -> motel
      expect(File('assets/audio/bgm_$name.wav').existsSync(), isTrue);
      expect(File('assets/audio/amb_$name.mp3').existsSync(), isTrue);
    }
  });
}

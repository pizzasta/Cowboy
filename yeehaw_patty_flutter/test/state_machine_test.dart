import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/components/effects.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/tuning.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';
import 'package:yeehaw_patty/ui/title_overlay.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<YeehawGame> freshGame() async {
    SharedPreferences.setMockInitialValues({
      'yp.hasSeenIntro': true,
      'yp.hasCompletedTutorial': true,
    });
    final game = YeehawGame(data: await GameData.load());
    // GameWidget normally registers these; register stand-ins so overlays work headless.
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
    return game;
  }

  test(
    'RIDE AGAIN resets lives, combo, clog meter, ranch, timers and multipliers',
    () async {
      final game = await freshGame();
      game.startRun();
      expect(game.state, GameState.playing);
      expect(game.wave, 1);

      // Make a mess of every system...
      game
        ..lives = 0
        ..streak = 9
        ..score = 999
        ..heat = 0.9
        ..clogged = true
        ..frozen = 1.2
        ..highNoonRemaining = 3
        ..feverRemaining = 4
        ..timeScale = 0.35
        ..supersized = true
        ..wave = 7
        ..gameOverCountdown = 0.5;
      game.ranchGlobs.add(RanchGlob(10, 10, 100));

      // ...then ride again.
      game.startRun();
      expect(game.state, GameState.playing);
      expect(game.lives, Tuning.startingLives);
      expect(game.streak, 0);
      expect(game.score, 0);
      expect(game.heat, 0);
      expect(game.clogged, isFalse);
      expect(game.frozen, 0);
      expect(game.ranchGlobs, isEmpty);
      expect(game.isHighNoon, isFalse);
      expect(game.isFever, isFalse);
      expect(game.timeScale, 1);
      expect(game.supersized, isFalse);
      expect(game.gameOverCountdown, isNull);
      expect(game.wave, 1);
    },
  );

  test(
    'pause and resume return to the exact state, and Back pauses gameplay',
    () async {
      final game = await freshGame();
      game.startRun();
      expect(game.handleBack(), isTrue); // Android Back during play -> pause
      expect(game.state, GameState.paused);
      game.resume();
      expect(game.state, GameState.playing);
    },
  );

  test(
    'quitting to the menu lands on the title state with nothing left running',
    () async {
      final game = await freshGame();
      game.startRun();
      game
        ..clogged = true
        ..feverRemaining = 3;
      game.quitToMenu();
      expect(game.state, GameState.title);
      expect(game.clogged, isFalse);
      expect(game.isFever, isFalse);
      expect(game.targets, isEmpty);
    },
  );

  test('secret endings: flawless beats Alvie, Alvie needs 10 pets', () {
    expect(
      YeehawGame.secretEndingFor(
        lostALife: false,
        saladsShot: 0,
        alviePets: 12,
      ),
      Ending.flawless,
    );
    expect(
      YeehawGame.secretEndingFor(lostALife: true, saladsShot: 0, alviePets: 10),
      Ending.alvie,
    );
    expect(
      YeehawGame.secretEndingFor(lostALife: false, saladsShot: 1, alviePets: 9),
      isNull,
    );
    expect(
      YeehawGame.secretEndingFor(lostALife: true, saladsShot: 2, alviePets: 0),
      isNull,
    );
  });

  test(
    'Healthy Choices: lettuce wig, traitor receipt, clean reset after',
    () async {
      final game = await freshGame();
      game.startRun();
      game.saladsShot = Tuning.healthyEndingSalads;
      game.startHealthyEnding();
      expect(game.state, GameState.victory);
      expect(game.ending, Ending.healthy);
      expect(game.data.unlockedHats, contains(Hat.lettuceWig));
      expect(game.data.endingsSeen, contains('healthy'));

      game.finishHealthyEnding();
      expect(game.state, GameState.gameOver);
      expect(game.lastRun!.traitor, isTrue);

      game.startRun(); // RIDE AGAIN
      expect(game.traitor, isFalse);
      expect(game.ending, Ending.justice);
      expect(game.alviePetsThisRun, 0);
      expect(game.lostALife, isFalse);
    },
  );

  test('backgrounding the app pauses the run without losing it', () async {
    final game = await freshGame();
    game.startRun();
    game
      ..score = 321
      ..lives = 2;
    game.appLifecycleChanged(AppLifecycleState.inactive);
    expect(game.state, GameState.paused);
    game.appLifecycleChanged(AppLifecycleState.resumed);
    expect(game.state, GameState.paused); // waits for the player
    expect(game.score, 321);
    expect(game.lives, 2);
    game.resume();
    expect(game.state, GameState.playing);
  });

  test('title flavor follows the clock', () {
    expect(TitleOverlay.flavorFor(23), contains('NIGHT SHIFT'));
    expect(TitleOverlay.flavorFor(2), contains('NIGHT SHIFT'));
    expect(TitleOverlay.flavorFor(7), contains('Breakfast'));
    expect(TitleOverlay.flavorFor(14), isNull);
    expect(TitleOverlay.isNight(4), isFalse);
  });

  test('Daily Special: stable all day, claimable once when done', () async {
    final game = await freshGame();
    final data = game.data;
    data.ensureDailyChallenge();
    final title = data.dailyTitle;
    data.ensureDailyChallenge(); // same day: same assignment
    expect(data.dailyTitle, title);
    expect(data.claimDailyReward(), isFalse); // not done yet
    // Finish it, whichever kind it is.
    if (data.dailySpecial != null) {
      data.completeDailySpecial();
    } else {
      data.save.setInt('yp.dailyProgress', data.dailyGoal);
    }
    expect(data.dailyComplete, isTrue);
    final gold = data.greasyGold;
    expect(data.claimDailyReward(), isTrue);
    expect(data.claimDailyReward(), isFalse);
    expect(data.greasyGold, gold + data.dailyReward);

    const tally = RunTally(
      wave: 5,
      burgers: 50,
      fries: 3,
      bestStreak: 12,
      saladsShot: 0,
      pettyCrits: 2,
      miniSliders: 6,
      ninetyNines: 2,
    );
    for (final s in DailySpecial.values) {
      expect(s.isMet(tally), isTrue, reason: s.name);
    }
  });

  test('outfits unlock, equip and persist', () async {
    final game = await freshGame();
    expect(game.data.equippedOutfit, Outfit.classic);
    game.data.equipOutfit(Outfit.goldenHour); // locked: ignored
    expect(game.data.equippedOutfit, Outfit.classic);
    expect(game.data.unlockOutfit(Outfit.goldenHour), isTrue);
    game.data.equipOutfit(Outfit.goldenHour);
    final reloaded = await GameData.load();
    expect(reloaded.equippedOutfit, Outfit.goldenHour);
  });
}

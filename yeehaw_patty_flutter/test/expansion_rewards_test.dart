// The extended story's rewards: everything is earned by playing (never
// bought, no chance involved). Chapter clears give an achievement, an
// outfit, an alien accessory and (twice) a condiment weapon; hidden
// encounters give their own achievements.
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
import 'package:yeehaw_patty/game/yeehaw_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void tap(YeehawGame g, Offset p) {
    g.pointerDown(p, pointer: 1);
    g.pointerUp(p, pointer: 1);
  }

  Future<YeehawGame> game(
    WidgetTester tester, {
    Map<String, Object> prefs = const {},
  }) async {
    SoundManager.enabled = false;
    SharedPreferences.setMockInitialValues({
      'yp.hasSeenIntro': true,
      'yp.hasCompletedTutorial': true,
      'yp.runsCompleted': 5,
      SaveManager.kChapterReached: Chapter.corporate.number,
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

  /// Into [c], past its opening postcard, with an empty road.
  void into(YeehawGame g, Chapter c) {
    g.startChapter(c);
    for (var t = 0.0; t < 9; t += 1 / 30) {
      g.update(1 / 30);
      g.debugClearTargets();
    }
    g.debugClearTargets();
  }

  Set<String> found(YeehawGame g) => g.data.save.handbookDiscoveries.toSet();

  group('earned, never bought', () {
    test('every expansion reward is tied to a story chapter', () {
      final outfits = [
        Outfit.vacation,
        Outfit.groceryEmployee,
        Outfit.investigator,
        Outfit.factoryWorker,
        Outfit.corporateExecutive,
      ];
      expect(outfits.length, 5);
      final accessories = AlienAccessory.values.where(
        (a) => a.earnedBy != null,
      );
      expect(
        accessories.map((a) => a.earnedBy).toSet(),
        Chapter.values.where((c) => c.isExpansion).toSet(),
      );
      for (final w in Weapon.values.where((w) => w.earnedBy != null)) {
        expect(w.cost, 0);
      }
    });

    testWidgets('clearing a chapter (and only that) unlocks its rewards; '
        'gold cannot buy them early', (tester) async {
      final g = await game(tester, prefs: {'yp.greasyGold': 999999});
      final d = g.data;
      expect(d.outfitEarned(Outfit.groceryEmployee), isFalse);
      expect(d.accessoryEarned(AlienAccessory.nameTag), isFalse);
      expect(d.isUnlocked(Weapon.relishScattergun), isFalse);
      expect(d.purchase(Weapon.relishScattergun), isFalse);
      expect(d.greasyGold, 999999, reason: 'nothing was charged');
      d.equipAccessory(AlienAccessory.nameTag);
      expect(d.alienAccessory, AlienAccessory.none);

      d.clearChapter(Chapter.grocery);
      expect(d.outfitEarned(Outfit.groceryEmployee), isTrue);
      expect(d.accessoryEarned(AlienAccessory.nameTag), isTrue);
      expect(d.isUnlocked(Weapon.relishScattergun), isTrue);
      expect(d.isUnlocked(Weapon.secretSauceSprayer), isFalse);
      expect(d.purchase(Weapon.relishScattergun), isTrue);
      expect(d.greasyGold, 999999);
      d.equipAccessory(AlienAccessory.nameTag);
      expect(d.alienAccessory, AlienAccessory.nameTag);

      // A reload keeps the equipped story weapon and the accessory.
      late GameData again;
      await tester.runAsync(() async => again = await GameData.load());
      expect(again.equipped, Weapon.relishScattergun);
      expect(again.alienAccessory, AlienAccessory.nameTag);
    });

    testWidgets('the death receipt never advertises a story weapon as '
        'something to buy', (tester) async {
      final g = await game(
        tester,
        prefs: {
          'yp.greasyGold': 999999,
          'yp.unlockedWeapons': [
            for (final w in Weapon.values)
              if (w.earnedBy == null) w.name,
          ],
        },
      );
      final goal = g.data.nextGoal() ?? '';
      for (final w in Weapon.values.where((w) => w.earnedBy != null)) {
        expect(goal, isNot(contains(w.title.toUpperCase())));
      }
    });

    testWidgets("beating a chapter's boss in play gives its achievement and "
        'outfit', (tester) async {
      final g = await game(tester);
      into(g, Chapter.motel);
      g.debugStartAtWave(13);
      for (var t = 0.0; t < 120; t += 1 / 30) {
        g.lives = 3;
        g.update(1 / 30);
        if (g.state != GameState.boss) g.debugClearTargets();
        if (g.state == GameState.boss) g.debugDefeatBoss();
        if (g.data.chaptersCleared.contains(Chapter.motel)) break;
      }
      expect(g.data.chaptersCleared, contains(Chapter.motel));
      expect(found(g), contains('award.chapter_motel'));
      expect(g.data.unlockedOutfits, contains(Outfit.vacation));
      expect(g.data.accessoryEarned(AlienAccessory.poolFloatie), isTrue);
      await tester.pump(const Duration(seconds: 10));
    });
  });

  group('the condiment weapons', () {
    testWidgets('a Relish Scattergun kill pops the nearest burger too (one, '
        'never a hazard, no chain)', (tester) async {
      final g = await game(tester);
      g.startRun();
      for (var t = 0.0; t < 1.5; t += 1 / 20) {
        g.update(1 / 20);
      }
      g.debugClearTargets();
      g.weapon = Weapon.relishScattergun;
      final a = g.debugPlace(TargetKind.classic, const Offset(150, 400));
      final near = g.debugPlace(TargetKind.classic, const Offset(200, 430));
      final next = g.debugPlace(TargetKind.classic, const Offset(230, 470));
      final salad = g.debugPlace(TargetKind.salad, const Offset(120, 450));
      final lives = g.lives;
      tap(g, Offset(a.x, a.y));
      expect(a.dead, isTrue);
      expect(near.dead, isTrue, reason: 'relished');
      expect(next.dead, isFalse, reason: 'no chain reaction');
      expect(salad.dead, isFalse);
      expect(g.lives, lives);
    });
  });

  group('hidden encounters', () {
    testWidgets('popping a pool floatie at the Motel', (tester) async {
      final g = await game(tester);
      into(g, Chapter.motel);
      final t = g.debugPlace(TargetKind.classic, const Offset(200, 420))
        ..floatie = true
        ..hp = 2;
      tap(g, Offset(t.x, t.y));
      expect(found(g), contains('award.no_lifeguard'));
    });

    testWidgets('firing the intern, and the whole leadership team', (
      tester,
    ) async {
      final g = await game(tester);
      into(g, Chapter.corporate);
      g.weapon = Weapon.rustySixShooter;
      final intern = g.debugPlace(TargetKind.classic, const Offset(200, 420))
        ..flag = 'INTERN';
      tap(g, Offset(intern.x, intern.y));
      expect(found(g), contains('award.unpaid_internship'));
      for (final (i, title) in ['VP', 'CFO', 'HR'].indexed) {
        for (var k = 0; k < 10; k++) {
          // No new spawns meanwhile: a real formation arriving would start a
          // new meeting (and rightly reset the tally).
          g.spawnTimer = 999;
          g.update(1 / 20); // the trigger cools down
        }
        final t = g.debugPlace(TargetKind.classic, Offset(110.0 + i * 85, 520))
          ..flag = title;
        tap(g, Offset(t.x, t.y));
      }
      expect(found(g), contains('award.restructuring'));
    });

    testWidgets('none of it happens outside the story', (tester) async {
      final g = await game(tester);
      g.startRun();
      for (var t = 0.0; t < 1.5; t += 1 / 20) {
        g.update(1 / 20);
      }
      g.debugClearTargets();
      final t = g.debugPlace(TargetKind.classic, const Offset(200, 420))
        ..flag = 'INTERN';
      tap(g, Offset(t.x, t.y));
      expect(found(g), isNot(contains('award.unpaid_internship')));
    });
  });
}

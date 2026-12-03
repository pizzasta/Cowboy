import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/save_manager.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/sprite_loader.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Alvie dialogue', () {
    test('respects the cooldown unless forced', () {
      final a = AlvieDialogue(cooldown: 6, rng: math.Random(1));
      expect(a.say(AlvieMoment.miss, 0), isNotNull);
      expect(a.say(AlvieMoment.miss, 3), isNull);
      expect(a.say(AlvieMoment.nearDeath, 3, force: true), isNotNull);
      expect(a.say(AlvieMoment.miss, 10), isNotNull);
    });

    test('never repeats one of his last few lines', () {
      final a = AlvieDialogue(cooldown: 0, memory: 4, rng: math.Random(7));
      final said = <String>[];
      for (var i = 0; i < 40; i++) {
        final line = a.say(AlvieMoment.miss, i.toDouble());
        if (line == null) continue;
        final recent = said.length > 4 ? said.sublist(said.length - 4) : said;
        expect(recent, isNot(contains(line)));
        said.add(line);
      }
      expect(said.length, greaterThan(10));
    });

    test('talks like a manager from Wave 8', () {
      final a = AlvieDialogue(cooldown: 0, rng: math.Random(3));
      final lines = {
        for (var i = 0; i < 6; i++)
          a.say(AlvieMoment.miss, i.toDouble(), manager: true),
      };
      expect(
        lines.any(
          (l) => AlvieDialogue.managerLines[AlvieMoment.miss]!.contains(l),
        ),
        isTrue,
      );
    });
  });

  group('Shift modifiers', () {
    test('combination keys are order-independent', () {
      expect(ShiftModifier.keyFor({}), 'none');
      expect(
        ShiftModifier.keyFor({
          ShiftModifier.understaffed,
          ShiftModifier.blackFriday,
        }),
        ShiftModifier.keyFor({
          ShiftModifier.blackFriday,
          ShiftModifier.understaffed,
        }),
      );
    });

    test('gold bonus stacks but is capped', () {
      expect(ShiftModifier.goldFor({}), 1);
      expect(ShiftModifier.goldFor({ShiftModifier.understaffed}), 2);
      expect(
        ShiftModifier.goldFor(ShiftModifier.values.toSet()),
        ShiftModifier.maxGoldMultiplier,
      );
    });

    test('high scores are kept per combination', () async {
      SharedPreferences.setMockInitialValues({});
      final save = await SaveManager.load();
      final bf = ShiftModifier.keyFor({ShiftModifier.blackFriday});
      expect(save.recordModifierScore(bf, 500), isTrue);
      expect(save.recordModifierScore('none', 200), isTrue);
      expect(save.recordModifierScore(bf, 100), isFalse);
      expect(save.modifierHighScores, {bf: 500, 'none': 200});
    });

    test('Understaffed and Budget Cuts change the run, not the save', () async {
      SharedPreferences.setMockInitialValues({
        'yp.hasSeenIntro': true,
        'yp.hasCompletedTutorial': true,
        'yp.greasyGold': 1000,
      });
      final data = await GameData.load();
      data.purchase(Weapon.mustardRepeater);
      data.toggleModifier(ShiftModifier.understaffed);
      data.toggleModifier(ShiftModifier.budgetCuts);
      final game = YeehawGame(data: data);
      for (final name in const [
        YeehawGame.ovTitle,
        YeehawGame.ovPause,
        YeehawGame.ovReceipt,
      ]) {
        game.overlays.addEntry(name, (_, _) => const SizedBox());
      }
      game.startRun();
      expect(game.lives, 1);
      expect(game.maxLives, 1);
      expect(game.weapon, Weapon.rustySixShooter);
      expect(data.equipped, Weapon.mustardRepeater); // purchase kept
      final reloaded = await GameData.load();
      expect(reloaded.activeModifiers, {
        ShiftModifier.understaffed,
        ShiftModifier.budgetCuts,
      });
    });
  });

  group('Interactive props', () {
    PropField field(Location l) {
      final f = PropField(rng: math.Random(1))..setLocation(l);
      f.layout(
        screen: const Size(390, 844),
        horizonY: 400,
        groundY: 640,
        backdrop: const Rect.fromLTWH(0, 0, 390, 844),
        aspect: (_) => 1,
      );
      return f;
    }

    test('props with no art yet stay hidden (no code-drawn stand-ins)', () {
      final f = PropField()
        ..setLocation(
          Location.fastFoodRestaurant,
          hasArt: (a) => a == 'prop_cactus' || a == 'hazard_tumbleweed',
        );
      final kinds = f.props.map((p) => p.kind).toSet();
      expect(kinds, contains(PropKind.cactus)); // cactus spots always fill
      expect(kinds, isNot(contains(PropKind.barrel)));
      // The Drive-Thru's painted window and sign are part of the backdrop art.
      expect(kinds, containsAll([PropKind.window, PropKind.sign]));
      f.setLocation(Location.gasStation, hasArt: (a) => a == 'prop_cactus');
      expect(f.props.every((p) => p.kind == PropKind.cactus), isTrue);
    });

    test('locations follow the story', () {
      expect(Location.forWave(1), Location.fastFoodRestaurant);
      expect(Location.forWave(5), Location.gasStation);
      expect(Location.forWave(8), Location.countyFair);
      expect(Location.forWave(10), Location.fastFoodRestaurant);
    });

    test('each location has its own kind of roadside', () {
      Set<PropKind> kinds(Location l) =>
          PropField.layouts[l]!.map((s) => s.kind).toSet();
      expect(
        kinds(Location.fastFoodRestaurant),
        containsAll([PropKind.cactus, PropKind.tumbleweed, PropKind.sign]),
      );
      expect(
        kinds(Location.gasStation),
        containsAll([PropKind.vehicle, PropKind.barrel, PropKind.sign]),
      );
      expect(
        kinds(Location.countyFair),
        containsAll([PropKind.window, PropKind.sign, PropKind.barrel]),
      );
    });

    test('hit counts match the design', () {
      expect(PropKind.vehicle.hp, 3);
      expect(PropKind.sign.hp, 1);
      expect(PropKind.window.hp, 2);
      expect(PropKind.barrel.hp, 2);
      expect(PropKind.barrel.explodes, isTrue);
      expect(PropKind.vehicle.explodes, isFalse);
    });

    test('placement is randomized per visit but stays off the road', () {
      final layouts = <String>{};
      for (var seed = 0; seed < 12; seed++) {
        final f = PropField(rng: math.Random(seed))
          ..setLocation(Location.gasStation);
        layouts.add(
          f.props
              .map((p) => '${p.kind.name}@${p.fx.toStringAsFixed(2)}')
              .join(','),
        );
        for (final p in f.props) {
          final roadX =
              Location.gasStation.vanishX +
              (0.5 - Location.gasStation.vanishX) * p.depth;
          expect((p.fx - roadX).abs(), greaterThan(0.05), reason: p.kind.name);
        }
      }
      expect(layouts.length, greaterThan(6)); // runs look different
    });

    test('signs get location-specific notices', () {
      final f = PropField(rng: math.Random(3))
        ..setLocation(Location.countyFair);
      final sign = f.props.firstWhere((p) => p.kind == PropKind.sign);
      expect(PropField.signMessages[Location.countyFair], contains(sign.label));
    });

    test('props break after their hit points, then ignore shots', () {
      final f = field(Location.gasStation);
      final car = f.props.firstWhere((p) => p.kind == PropKind.vehicle);
      final at = car.rect.center;
      for (var i = 0; i < PropKind.vehicle.hp - 1; i++) {
        expect(f.hit(car, at).broke, isFalse);
      }
      expect(f.hit(car, at).broke, isTrue);
      expect(f.hitTest(at), isNot(car));
    });

    test('chain reactions find nearby props', () {
      final f = field(Location.gasStation);
      final barrels = f.props.where((p) => p.kind == PropKind.barrel).toList();
      expect(f.near(barrels.first.rect.center, 80), contains(barrels.last));
    });

    test('collectibles come from the current location and never repeat', () {
      final f = field(Location.countyFair);
      final booth = f.props.firstWhere((p) => p.kind == PropKind.window);
      final found = <String>{};
      for (var i = 0; i < 200; i++) {
        final c = f.rollCollectible(booth, found);
        if (c == null) continue;
        expect(c.location, Location.countyFair);
        expect(found.add(c.saveId), isTrue);
      }
      expect(found.length, 2);
    });
  });

  test('every image the code asks for is registered (no runtime crash)', () {
    final names = GameArt.names.toSet();
    final used = <String>{};
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      used.addAll(
        RegExp(r"art\['([a-zA-Z0-9_]+)'\]").allMatches(src).map((m) => m[1]!),
      );
      used.addAll(
        RegExp(r"ArtImage\(\s*'([a-zA-Z0-9_]+)'")
            .allMatches(src)
            .map((m) => m[1]!),
      );
    }
    expect(used.difference(names), isEmpty);
  });

  test('every sound and music track has a real audio file', () {
    final files = Directory('assets/audio')
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last.split('.').first)
        .toSet();
    final needed = {
      for (final s in Sfx.values)
        if (!s.file.startsWith('vo_')) s.file, // voice lines are recorded later
      SoundManager.musicFile,
      SoundManager.feverMusicFile,
      SoundManager.titleMusic,
      SoundManager.bossMusic,
      SoundManager.nightMusic,
    };
    expect(needed.difference(files), isEmpty);
  });
}

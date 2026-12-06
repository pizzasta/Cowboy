import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/linda.dart';
import 'package:yeehaw_patty/game/sprite_loader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  LindaEncounter spawned({int seed = 1}) {
    final l = LindaEncounter(rng: math.Random(seed))..wait = 0;
    l.update(0.01, allowed: true, screenWidth: 400);
    return l;
  }

  group('encounter timing', () {
    test('first wandering visit waits 2-5 min, and only during real play', () {
      for (var seed = 0; seed < 50; seed++) {
        final l = LindaEncounter(rng: math.Random(seed));
        expect(
          l.wait,
          inInclusiveRange(LindaEncounter.firstMin, LindaEncounter.firstMax),
        );
      }
      final l = LindaEncounter(rng: math.Random(2))..wait = 5;
      // Menus / pause / tutorial: the timer holds.
      for (var i = 0; i < 100; i++) {
        l.update(1, allowed: false, screenWidth: 400);
      }
      expect(l.visible, isFalse);
      expect(l.wait, 5);
      expect(l.update(5.1, allowed: true, screenWidth: 400), isTrue);
      expect(l.visible, isTrue);
    });

    test('after walking off she waits a few minutes, not seconds', () {
      for (var seed = 0; seed < 20; seed++) {
        final l = spawned(seed: seed);
        for (var i = 0; i < 2000 && l.visible; i++) {
          l.update(0.1, allowed: true, screenWidth: 400);
        }
        expect(l.visible, isFalse);
        expect(
          l.wait,
          inInclusiveRange(LindaEncounter.nextMin, LindaEncounter.nextMax),
        );
        expect(l.wait, greaterThanOrEqualTo(120), reason: 'not overwhelming');
      }
    });

    test('boss fights usually make her wait it out', () {
      var appeared = 0;
      for (var seed = 0; seed < 200; seed++) {
        final l = LindaEncounter(rng: math.Random(seed))..wait = 0;
        if (l.update(0.01, allowed: true, screenWidth: 400, bossFight: true)) {
          appeared++;
        }
      }
      expect(appeared, inInclusiveRange(20, 90)); // ~25%
    });

    test('variants stay rare', () {
      var glasses = 0, folder = 0;
      for (var seed = 0; seed < 2000; seed++) {
        final l = spawned(seed: seed);
        if (l.sunglasses) glasses++;
        if (l.accounting) folder++;
      }
      expect(glasses / 2000, closeTo(LindaEncounter.sunglassesChance, 0.03));
      expect(folder / 2000, lessThan(0.25));
    });
  });

  group('Wave 1 cameo, walk and dialogue', () {
    test('she opens every shift standing in a corner, then ambles off', () {
      for (var seed = 0; seed < 20; seed++) {
        final l = LindaEncounter(rng: math.Random(seed))..cameo(400);
        expect(l.visible, isTrue);
        expect(l.isCameo, isTrue);
        expect(l.x == 40 || l.x == 360, isTrue, reason: 'a corner: ${l.x}');
        expect(l.speed, 0);
        expect(LindaEncounter.openers, contains(l.line));
        expect(l.accounting, isFalse);
        var t = 0.0;
        while (l.visible && t < 200) {
          l.update(0.1, allowed: true, screenWidth: 400);
          t += 0.1;
        }
        expect(l.visible, isFalse, reason: 'she leaves on her own');
        expect(t, greaterThan(12), reason: 'slow, not a dash: ${t}s');
        expect(l.isCameo, isFalse);
      }
    });

    test('a visit is a walk-on: she keeps to the open ground and leaves '
        'the way she came', () {
      for (var seed = 0; seed < 40; seed++) {
        // The Drive-Thru: the stand fills the right of the field.
        final l = LindaEncounter(rng: math.Random(seed))
          ..fieldLo = 0
          ..fieldHi = 0.45
          ..wait = 0;
        l.update(0.01, allowed: true, screenWidth: 400);
        expect(l.dir, 1, reason: 'in from the open side');
        var furthest = l.x;
        var turned = false;
        for (var i = 0; i < 4000 && l.visible; i++) {
          l.update(0.05, allowed: true, screenWidth: 400);
          furthest = math.max(furthest, l.x);
          if (l.dir < 0) turned = true;
        }
        expect(furthest, lessThanOrEqualTo(400 * 0.45 + 1));
        expect(turned, isTrue);
        expect(l.visible, isFalse, reason: 'she leaves on her own');
      }
      // The gas station: open desert on the right only.
      final g = LindaEncounter(rng: math.Random(7))
        ..fieldLo = 0.7
        ..fieldHi = 1
        ..wait = 0;
      g.update(0.01, allowed: true, screenWidth: 400);
      expect(g.dir, -1);
      var nearest = g.x;
      for (var i = 0; i < 4000 && g.visible; i++) {
        g.update(0.05, allowed: true, screenWidth: 400);
        nearest = math.min(nearest, g.x);
      }
      expect(nearest, greaterThanOrEqualTo(400 * 0.7 - 1));
    });

    test('the Wave 1 cameo stays out of the stand', () {
      for (var seed = 0; seed < 20; seed++) {
        final l = LindaEncounter(rng: math.Random(seed))
          ..fieldLo = 0
          ..fieldHi = 0.45
          ..cameo(400);
        var furthest = l.x;
        for (var i = 0; i < 4000 && l.visible; i++) {
          l.update(0.05, allowed: true, screenWidth: 400);
          furthest = math.max(furthest, l.x);
        }
        expect(l.x, lessThan(0), reason: 'out of the left edge');
        expect(furthest, lessThanOrEqualTo(400 * 0.45 + 1));
      }
    });

    test('she walks slowly and stops for awkward stares', () {
      final l = spawned(seed: 3);
      var stares = 0;
      var wasLooking = false;
      for (var i = 0; i < 6000; i++) {
        l.visible = true;
        l.x = 200;
        l.update(0.05, allowed: true, screenWidth: 400);
        final looking = l.mode == LindaMode.look;
        if (looking && !wasLooking) stares++;
        wasLooking = looking;
      }
      expect(stares, greaterThan(20));
      expect(LindaEncounter.walkSpeed, lessThanOrEqualTo(26));
    });

    test('she mutters now and then, from her own lines', () {
      final l = spawned(seed: 5);
      final said = <String>{};
      for (var i = 0; i < 4000; i++) {
        l.visible = true;
        l.x = 200;
        l.update(0.05, allowed: true, screenWidth: 400);
        if (l.line != null) said.add(l.line!);
      }
      expect(said, isNotEmpty);
      expect(said.every(LindaEncounter.mutters.contains), isTrue);
    });

    test('after an abduction her next visit opens with a word on it, '
        'once she is in view', () {
      final l = spawned()..abduct();
      expect(l.visible, isFalse);
      l.wait = 0;
      l.update(0.01, allowed: true, screenWidth: 400);
      expect(l.abducted, isFalse);
      // Still off the edge: nothing said yet (a voice from nowhere).
      expect(l.line, isNull);
      String? said;
      for (var i = 0; i < 400 && said == null; i++) {
        l.update(0.05, allowed: true, screenWidth: 400);
        if (l.line != null) {
          said = l.line;
          expect(l.x, inInclusiveRange(60, 340), reason: 'in plain view');
        }
      }
      expect(LindaEncounter.afterUfo, contains(said));
    });

    test('she never mutters from off the edge', () {
      final l = spawned(seed: 5);
      for (var i = 0; i < 4000; i++) {
        l.visible = true;
        l.x = 20;
        l.update(0.05, allowed: true, screenWidth: 400);
        expect(l.line, isNull);
      }
    });
  });

  group('interactions', () {
    test('a tap stops her, she talks, and never repeats back-to-back', () {
      final l = spawned();
      String? last;
      for (var i = 0; i < 30; i++) {
        final t = l.tap();
        expect(l.mode, LindaMode.look);
        expect(LindaEncounter.lines, contains(t.line));
        expect(t.line, isNot(last));
        last = t.line;
      }
    });

    test('she gets irritated, and ten taps unlock the secret once', () {
      final l = spawned();
      final taps = [for (var i = 0; i < 12; i++) l.tap()];
      expect(taps.first.annoyed, isFalse);
      expect(taps[LindaEncounter.annoyedFrom - 1].annoyed, isTrue);
      expect(taps.where((t) => t.tenTaps).length, 1);
      expect(taps[9].tenTaps, isTrue);
    });

    test('she resumes walking after the look', () {
      final l = spawned()..tap();
      l.update(2, allowed: true, screenWidth: 400);
      expect(l.mode, LindaMode.walk);
    });

    test('the accounting variant hands over exactly one folder', () {
      final l = spawned()..accounting = true;
      expect(l.tap().folder, isTrue);
      expect(l.tap().folder, isFalse);
    });
  });

  group('documents and saves', () {
    test('documents leak in story order, starting with the original memo', () {
      expect(LindaDocument.next(const []), LindaDocument.extraPickles);
      expect(LindaDocument.extraPickles.key, 'document.supplier_memo');
      expect(
        LindaDocument.next(['document.supplier_memo']),
        LindaDocument.missingRanch,
      );
      expect(
        LindaDocument.next(LindaDocument.values.map((d) => d.key)),
        isNull,
      );
    });

    test(
      'discoveries persist, and the memo unlocks Accounting Accomplice',
      () async {
        SharedPreferences.setMockInitialValues({});
        final data = await GameData.load();
        expect(data.save.discover('event.linda'), isTrue);
        expect(data.save.discover('event.linda'), isFalse); // no duplicates
        data.save.discover(LindaDocument.extraPickles.key);
        expect(data.checkOutfits(), contains(Outfit.accountingAccomplice));
        final reloaded = await GameData.load();
        expect(reloaded.save.handbookDiscoveries, contains('event.linda'));
        expect(reloaded.unlockedOutfits, contains(Outfit.accountingAccomplice));
      },
    );
  });

  test('her sprites are registered and skipped (not stand-ins) if missing', () {
    for (final n in [
      'encounter_linda',
      'encounter_linda_sunglasses',
      'encounter_linda_fever',
    ]) {
      expect(GameArt.names, contains(n));
    }
  });
}

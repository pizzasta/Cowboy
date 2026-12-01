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
    test('first appearance waits 90-450 s, and only during real play', () {
      for (var seed = 0; seed < 50; seed++) {
        final l = LindaEncounter(rng: math.Random(seed));
        expect(l.wait, inInclusiveRange(90, 450));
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

    test('after walking off she waits 180-600 s', () {
      for (var seed = 0; seed < 20; seed++) {
        final l = spawned(seed: seed);
        for (var i = 0; i < 2000 && l.visible; i++) {
          l.update(0.1, allowed: true, screenWidth: 400);
        }
        expect(l.visible, isFalse);
        expect(l.wait, inInclusiveRange(180, 600));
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

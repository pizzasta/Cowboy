// Nothing spawns, travels or bounces behind the top HUD (audit item 6).
import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/targets.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';
import 'package:yeehaw_patty/ui/intercom_banner.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<YeehawGame> boot(
    WidgetTester tester,
    Vector2 screen,
    EdgeInsets insets,
  ) async {
    SoundManager.enabled = false;
    SharedPreferences.setMockInitialValues({
      'yp.hasSeenIntro': true,
      'yp.hasCompletedTutorial': true,
      'yp.runsCompleted': 3,
    });
    late YeehawGame game;
    await tester.runAsync(() async {
      game = YeehawGame(data: await GameData.load());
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
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      await game.art.load(game.images, manifest.listAssets());
    });
    game.onGameResize(screen);
    game.updateSafeArea(insets);
    return game;
  }

  // Small phone, notched phone, big phone, tablet.
  final screens = <String, (Vector2, EdgeInsets)>{
    '320x568': (Vector2(320, 568), EdgeInsets.only(top: 20)),
    '390x844 notch': (Vector2(390, 844), EdgeInsets.only(top: 47, bottom: 34)),
    '430x932 island': (Vector2(430, 932), EdgeInsets.only(top: 59, bottom: 34)),
    '768x1024 tablet': (Vector2(768, 1024), EdgeInsets.only(top: 24)),
  };

  for (final e in screens.entries) {
    testWidgets('no live target is ever behind the HUD on ${e.key}', (
      tester,
    ) async {
      final g = await boot(tester, e.value.$1, e.value.$2);
      g.debugBot('skilled');
      g.startRun();
      expect(g.debugHudBottom, greaterThan(e.value.$2.top + 100));
      var intercomFrames = 0;
      final kinds = <TargetKind>{};
      final bad = <String>[];
      var maxWave = 0;
      for (var t = 0.0; t < 900; t += 1 / 30) {
        g.lives = math.max(g.lives, 6);
        g.update(1 / 30);
        if (g.state == GameState.victory || g.debugClears.isNotEmpty) break;
        maxWave = math.max(maxWave, g.wave);
        // While the intercom reads a story line, its panel is HUD too.
        final hud = g.debugHudBottom;
        if (g.intercom.value != null) {
          intercomFrames++;
          expect(hud, greaterThan(e.value.$2.top + 150));
        }
        for (final tg in g.targets) {
          if (tg.dead || tg.kind == TargetKind.debris) continue;
          if (tg.motion == Motion.fixed && tg.dropHeight > 0) continue;
          if (tg.freeze > 100) continue; // the UFO's held victim
          kinds.add(tg.kind);
          final spriteTop = tg.y - tg.baseHeight * tg.scale / 2;
          if (spriteTop < hud && bad.length < 5) {
            bad.add(
              'w${g.wave} ${tg.kind.name} ${tg.motion.name} '
              'top ${spriteTop.toStringAsFixed(0)} < ${hud.toStringAsFixed(0)}',
            );
          }
        }
      }
      expect(bad, isEmpty);
      expect(intercomFrames, greaterThan(0), reason: 'no story line seen');
      expect(maxWave, greaterThanOrEqualTo(10), reason: 'campaign stalled');
      expect(kinds.length, greaterThan(5), reason: 'saw $kinds');
    });
  }

  testWidgets('the intercom panel holds spawns and uses its measured size', (
    tester,
  ) async {
    final g = await boot(
      tester,
      Vector2(390, 844),
      const EdgeInsets.only(top: 47),
    );
    g.startRun();
    // Past Wave 1's own intercom line (3.5 s).
    for (var i = 0; i < 150; i++) {
      g.update(1 / 30);
    }
    expect(g.intercom.value, isNull);
    final before = g.debugHudBottom;
    g.intercomBottom = 47 + 150 + 120.0; // large text: a tall panel
    g.intercom.value = 'Order up!';
    expect(g.debugHudBottom, greaterThanOrEqualTo(47 + 150 + 120.0));
    expect(g.debugHudBottom, greaterThan(before));
    g.targets.clear();
    for (var i = 0; i < 90; i++) {
      g.update(1 / 30);
    }
    expect([
      for (final t in g.targets)
        if (!t.dead) t.kind,
    ], isEmpty);
    g.intercom.value = null;
    expect(g.debugHudBottom, before);
  });

  testWidgets('the intercom reports a taller panel at large text sizes', (
    tester,
  ) async {
    Future<double?> bottomAt(double scale) async {
      double? bottom;
      final line = ValueNotifier<String?>(null);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(390, 844),
              padding: const EdgeInsets.only(top: 47),
              textScaler: TextScaler.linear(scale),
            ),
            child: Stack(
              children: [
                IntercomBanner(line: line, onBottom: (y) => bottom = y),
              ],
            ),
          ),
        ),
      );
      line.value = 'Two number fours, a salad, and whatever that was.';
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      return bottom;
    }

    final normal = await bottomAt(1);
    final large = await bottomAt(2);
    expect(normal, isNotNull);
    expect(normal!, greaterThan(47 + 150 + 40));
    expect(large!, greaterThan(normal + 20));
  });
}

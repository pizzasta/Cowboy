// Every menu overlay, rendered with the real fonts on small, notched and
// large screens. Any RenderFlex overflow fails the test.
import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';
import 'package:yeehaw_patty/ui/badges_overlay.dart';
import 'package:yeehaw_patty/ui/daily_special_overlay.dart';
import 'package:yeehaw_patty/ui/death_receipt_overlay.dart';
import 'package:yeehaw_patty/ui/drive_thru_gamble_overlay.dart';
import 'package:yeehaw_patty/ui/pause_overlay.dart';
import 'package:yeehaw_patty/ui/secret_menu_overlay.dart';
import 'package:yeehaw_patty/ui/settings_overlay.dart';
import 'package:yeehaw_patty/ui/shift_modifiers_overlay.dart';
import 'package:yeehaw_patty/ui/stats_overlay.dart';
import 'package:yeehaw_patty/ui/title_overlay.dart';
import 'package:yeehaw_patty/ui/loading_screen.dart';
import 'package:yeehaw_patty/ui/unlock_reveal.dart';
import 'package:yeehaw_patty/ui/weapon_shop_overlay.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    for (final (family, file) in const [
      ('Rye', 'assets/fonts/Rye-Regular.ttf'),
      ('SpecialElite', 'assets/fonts/SpecialElite-Regular.ttf'),
      ('CourierPrime', 'assets/fonts/CourierPrime-Bold.ttf'),
    ]) {
      final loader = FontLoader(family)..addFont(rootBundle.load(file));
      await loader.load();
    }
  });

  final screens = <String, (Size, EdgeInsets)>{
    'iPhone SE 1st gen 320x568': (const Size(320, 568), EdgeInsets.zero),
    'small Android 360x640': (const Size(360, 640), EdgeInsets.zero),
    'notched 375x812': (
      const Size(375, 812),
      const EdgeInsets.only(top: 44, bottom: 34),
    ),
    'large 430x932': (
      const Size(430, 932),
      const EdgeInsets.only(top: 59, bottom: 34),
    ),
    'tablet 768x1024': (const Size(768, 1024), EdgeInsets.zero),
  };

  final overlays = <String, Widget Function(YeehawGame)>{
    'title': (g) => TitleOverlay(game: g),
    'pause': (g) => PauseOverlay(game: g),
    'gamble': (g) => DriveThruGambleOverlay(game: g),
    'receipt': (g) => DeathReceiptOverlay(game: g),
    'shop': (g) => WeaponShopOverlay(game: g),
    'badges': (g) => BadgesOverlay(game: g),
    'settings': (g) => SettingsOverlay(game: g),
    'stats': (g) => StatsOverlay(game: g),
    'daily': (g) => DailySpecialOverlay(game: g),
    'secret': (g) => SecretMenuOverlay(game: g),
    'modifiers': (g) => ShiftModifiersOverlay(game: g),
    // The longest tagline in the shop.
    'weapon reveal': (g) =>
        WeaponReveal(weapon: Weapon.goldenSpatula, onClose: () {}),
    'loading': (g) => const LoadingScreen(),
  };

  for (final screen in screens.entries) {
    testWidgets('every menu fits on ${screen.key}', (tester) async {
      SoundManager.enabled = false;
      SharedPreferences.setMockInitialValues({
        'yp.hasSeenIntro': true,
        'yp.hasCompletedTutorial': true,
        'yp.runsCompleted': 5,
        // Worst-case text: a long-time player with a huge balance.
        'yp.greasyGold': 2147483647,
        'yp.highScore': 2147483647,
        'yp.stat.burgersBlasted': 2147483647,
      });
      final data = await GameData.load();
      final game = YeehawGame(data: data);
      await tester.runAsync(() async {
        final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
        await game.art.load(game.images, manifest.listAssets());
      });
      game.onGameResize(Vector2(screen.value.$1.width, screen.value.$1.height));
      // The longest receipt this build can print.
      game.lastRun = RunSummary(
        score: 2147483647,
        gold: 2147483647,
        highScore: 2147483647,
        isNewHighScore: true,
        epitaph: 'Ranch on the lens. She never saw it.',
        lines: const [],
        newBadges: const [],
        wave: 99,
        review: 'PROMOTION DENIED. TOO GOOD AT THIS. — ALVIE',
        reviewer: 'hungry_in_tucson',
        nextGoal: 'CORPORATE LIABILITY IN 2499 BURGERS',
        weaponNote: 'THE GOLDEN SPATULA SAVED 999 SHOTS',
      );

      tester.view.physicalSize = screen.value.$1 * 2;
      tester.view.devicePixelRatio = 2;
      tester.view.padding = FakeViewPadding(
        top: screen.value.$2.top * 2,
        bottom: screen.value.$2.bottom * 2,
      );
      addTearDown(tester.view.reset);

      final failures = <String>[];
      for (final o in overlays.entries) {
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Scaffold(backgroundColor: Colors.black, body: o.value(game)),
          ),
        );
        await tester.pump(const Duration(seconds: 3));
        final error = tester.takeException();
        if (error != null) failures.add('${o.key}: $error');
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 3));
        tester.takeException();
      }
      expect(failures, isEmpty, reason: failures.join('\n'));
    });
  }

  for (final scale in [1.3, 2.0]) {
    testWidgets('every menu survives ${scale}x system text on 375x667', (
      tester,
    ) async {
      SoundManager.enabled = false;
      SharedPreferences.setMockInitialValues({
        'yp.hasSeenIntro': true,
        'yp.hasCompletedTutorial': true,
        'yp.runsCompleted': 5,
      });
      final game = YeehawGame(data: await GameData.load());
      await tester.runAsync(() async {
        final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
        await game.art.load(game.images, manifest.listAssets());
      });
      game.onGameResize(Vector2(375, 667));
      tester.view.physicalSize = const Size(750, 1334);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final failures = <String>[];
      for (final o in overlays.entries) {
        if (o.key == 'receipt') continue; // needs a finished run
        await tester.pumpWidget(
          MaterialApp(home: Scaffold(body: o.value(game))),
        );
        await tester.pump(const Duration(seconds: 3));
        final error = tester.takeException();
        if (error != null) failures.add('${o.key}: $error');
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 3));
        tester.takeException();
      }
      expect(failures, isEmpty, reason: failures.join('\n'));
    });
  }
}

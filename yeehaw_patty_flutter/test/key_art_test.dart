// The title painting: the opening, the main menu written over it, and the
// way into Wave 1. The painting is never stretched, the portrait and Patty
// stay in view on every screen, the opening runs 3-5 seconds and can be
// skipped, and PULL UP TO THE WINDOW clocks Patty in.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/chapters.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/sprite_loader.dart';
import 'package:yeehaw_patty/game/voice_bank.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';
import 'package:yeehaw_patty/ui/key_art_stage.dart';
import 'package:yeehaw_patty/ui/title_overlay.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    for (final (family, file) in const [
      ('Rye', 'assets/fonts/Rye-Regular.ttf'),
      ('SpecialElite', 'assets/fonts/SpecialElite-Regular.ttf'),
    ]) {
      final loader = FontLoader(family)..addFont(rootBundle.load(file));
      await loader.load();
    }
  });

  // Phones (with and without a notch), tablets both ways, desktop browsers.
  const screens = <String, (Size, double)>{
    'iPhone SE 1st gen': (Size(320, 568), 20),
    'small Android': (Size(360, 640), 24),
    'iPhone SE': (Size(375, 667), 20),
    'notched iPhone': (Size(390, 844), 47),
    'large phone': (Size(430, 932), 59),
    'iPad portrait': (Size(768, 1024), 24),
    'iPad landscape': (Size(1024, 768), 24),
    'laptop browser': (Size(1440, 900), 0),
    'ultrawide browser': (Size(2560, 1080), 0),
  };

  group('the painting on every screen', () {
    test('its own size matches the file', () {
      final bytes = File('assets/images/key_art.jpg').readAsBytesSync();
      expect(bytes.length, lessThan(1500000), reason: 'quick to download');
    });

    for (final s in screens.entries) {
      test('${s.key}: covers the screen, unstretched, portrait in view', () {
        final (view, inset) = s.value;
        final p = KeyArt.place(view, topInset: inset);
        final dest = p.dest;
        // Covers everything below the notch, at the painting's proportions.
        if (view.width / (view.height - inset) <=
            KeyArt.art.width / KeyArt.art.height) {
          expect(dest.left, lessThanOrEqualTo(0.001));
          expect(dest.right, greaterThanOrEqualTo(view.width - 0.001));
          expect(p.coversWidth(view), isTrue);
        } else {
          // Ultrawide: all of it, centred (its blurred copy fills the sides).
          expect(dest.center.dx, closeTo(view.width / 2, 0.5));
          expect(p.coversWidth(view), isFalse);
        }
        expect(dest.top, lessThanOrEqualTo(inset + 0.001));
        expect(dest.bottom, greaterThanOrEqualTo(view.height - 0.001));
        expect(
          dest.width / dest.height,
          closeTo(KeyArt.art.width / KeyArt.art.height, 1e-9),
        );
        // Patty's portrait: whole, and clear of the notch.
        final ring = p.medallion;
        expect(ring.left, greaterThanOrEqualTo(0));
        expect(ring.right, lessThanOrEqualTo(view.width));
        expect(ring.top, greaterThanOrEqualTo(inset));
        // Patty herself is on screen (at least her middle).
        final patty = p.mapRect(KeyArt.patty);
        expect(patty.center.dx, inInclusiveRange(0, view.width));
        expect(patty.center.dy, inInclusiveRange(0, view.height));
        expect(patty.top, lessThan(view.height), reason: 'her hat shows');
      });
    }

    test('the push-in ends on the drive-thru', () {
      const view = Size(390, 844);
      final p = KeyArt.place(view, focus: KeyArt.driveThru, zoom: 1.5);
      final door = p.map(KeyArt.driveThru);
      expect(door.dx, closeTo(view.width / 2, view.width * 0.15));
      expect(p.scale, greaterThan(KeyArt.place(view).scale * 1.4));
    });
  });

  group('the opening', () {
    test('runs 3 to 5 seconds; Reduced Motion is shorter and still', () {
      const t = KeyArtTimeline.normal;
      expect(t.length, inInclusiveRange(3.0, 5.0));
      expect(KeyArtTimeline.calm.length, lessThan(t.length));
      expect(KeyArtTimeline.calm.camera(0), 1, reason: 'no camera move');
      for (final tl in [t, KeyArtTimeline.calm]) {
        for (final part in [
          tl.desert,
          tl.camera,
          tl.dusk,
          tl.portrait,
          tl.title,
          tl.subtitle,
          tl.tagline,
          tl.controls,
        ]) {
          expect(part(tl.length), closeTo(1, 1e-9));
        }
        // In order: desert, portrait, title, subtitle, buttons.
        double start(double Function(double) f) {
          var x = 0.0;
          while (f(x) == 0 && x < tl.length) {
            x += 0.01;
          }
          return x;
        }

        expect(start(tl.desert), lessThan(start(tl.portrait)));
        expect(start(tl.portrait), lessThan(start(tl.title)));
        expect(start(tl.title), lessThan(start(tl.subtitle)));
        expect(start(tl.subtitle), lessThan(start(tl.controls)));
        // The dusk is gone by the time the portrait has fully arrived.
        expect(tl.dusk(tl.length), 1);
      }
    });

    test('paints every moment without error', () async {
      final image = await _keyArt();
      for (final mode in KeyArtMode.values) {
        for (final t in [0.0, 0.5, 1.0, 1.6, 2.4, 3.6]) {
          for (final reduced in [false, true]) {
            final recorder = ui.PictureRecorder();
            KeyArtPainter(
              image: image,
              mode: mode,
              revealT: t,
              enterT: t / 3.6,
              ambientT: t * 10,
              topInset: 47,
              reduced: reduced,
            ).paint(Canvas(recorder), const Size(390, 844));
            recorder.endRecording().dispose();
          }
        }
      }
    });
  });

  group('the main menu', () {
    testWidgets('title, subtitle at 60%, tagline, every door', (tester) async {
      final g = await _game(tester);
      await _pumpTitle(tester, g, const Size(390, 844));
      expect(find.text('YEEHAW PATTY'), findsWidgets);
      expect(find.text('COWGIRL vs. CHEESEBURGER'), findsWidgets);
      expect(find.text(TitleOverlay.tagline), findsOneWidget);
      for (final door in [
        'PULL UP TO THE WINDOW',
        'WEAPON SHOP',
        'DAILY SPECIAL',
        'BADGES',
        'STATS',
        'SETTINGS',
        'HIGH SCORE COMBO',
        'GREASY GOLD',
      ]) {
        expect(find.text(door), findsOneWidget, reason: door);
      }
      final title = tester.widget<Text>(find.text('YEEHAW PATTY').last);
      final sub = tester.widget<Text>(
        find.text('COWGIRL vs. CHEESEBURGER').last,
      );
      expect(sub.style!.fontSize! / title.style!.fontSize!, closeTo(0.6, 1e-6));
      // Both fit on one line in the column.
      for (final f in [
        find.text('YEEHAW PATTY'),
        find.text('COWGIRL vs. CHEESEBURGER'),
      ]) {
        expect(tester.getSize(f.last).width, lessThanOrEqualTo(358 + 0.5));
      }
      await _unmount(tester);
    });

    for (final s in screens.entries) {
      testWidgets('${s.key}: the title sits under the portrait; the buttons '
          'are big enough to tap', (tester) async {
        final (view, inset) = s.value;
        final g = await _game(tester);
        // The menu lives in the playfield (portrait), centred in the window.
        final play = Size(
          view.width.clamp(0, view.height * 0.62).toDouble(),
          view.height,
        );
        await _pumpTitle(tester, g, view, playfield: play, inset: inset);
        expect(tester.takeException(), isNull);
        final ring = KeyArt.place(view, topInset: inset).medallion;
        final title = tester.getRect(find.text('YEEHAW PATTY').last);
        expect(title.top, greaterThanOrEqualTo(ring.bottom - 1));
        expect(title.top, lessThan(ring.bottom + 40));
        expect(
          title.center.dx,
          closeTo(view.width / 2, 2),
          reason: 'centred under the portrait',
        );
        for (final door in ['PULL UP TO THE WINDOW', 'WEAPON SHOP', 'STATS']) {
          final r = tester.getRect(
            find
                .ancestor(of: find.text(door), matching: find.byType(Semantics))
                .first,
          );
          expect(r.height, greaterThanOrEqualTo(43.99), reason: door);
        }
        await _unmount(tester);
      });
    }

    testWidgets('the opening reveals the menu in order, and a tap skips it', (
      tester,
    ) async {
      final g = await _game(tester);
      g.keyArt.value = KeyArtMode.reveal;
      await _pumpTitle(tester, g, const Size(390, 844), settle: false);
      double opacityOf(String text) {
        final o = find.ancestor(
          of: find.text(text).last,
          matching: find.byType(Opacity),
        );
        return tester.widget<Opacity>(o.first).opacity;
      }

      await tester.pump(const Duration(milliseconds: 500));
      expect(opacityOf('YEEHAW PATTY'), 0);
      expect(opacityOf('PULL UP TO THE WINDOW'), 0);
      await tester.pump(const Duration(milliseconds: 2400)); // 2.9 s
      expect(opacityOf('YEEHAW PATTY'), greaterThan(0.9));
      expect(opacityOf('PULL UP TO THE WINDOW'), 0);
      await tester.pump(const Duration(seconds: 1)); // 3.9 s: done
      expect(g.keyArt.value, KeyArtMode.menu);
      expect(opacityOf('PULL UP TO THE WINDOW'), 1);

      // Again, skipped with a tap.
      g.keyArt.value = KeyArtMode.backdrop;
      await tester.pump();
      g.keyArt.value = KeyArtMode.reveal;
      await _pumpTitle(tester, g, const Size(390, 844), settle: false);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tapAt(const Offset(195, 600));
      await tester.pump();
      expect(g.keyArt.value, KeyArtMode.menu);
      expect(opacityOf('PULL UP TO THE WINDOW'), 1);
      await _unmount(tester);
    });

    testWidgets('PULL UP fades the menu, and only once', (tester) async {
      final g = await _game(tester);
      g.quitToMenu();
      g.finishReveal();
      await _pumpTitle(tester, g, const Size(390, 844));
      await tester.tap(find.text('PULL UP TO THE WINDOW'));
      await tester.pump();
      expect(g.keyArt.value, KeyArtMode.enter);
      await tester.pump(const Duration(milliseconds: 400));
      final fade = tester.widget<AnimatedOpacity>(
        find.byType(AnimatedOpacity).first,
      );
      expect(fade.opacity, 0);
      g.pullUp(); // a second tap does nothing
      expect(g.keyArt.value, KeyArtMode.enter);
      await _unmount(tester);
    });
  });

  group('into Wave 1', () {
    testWidgets('the guitar, the shift, the fade, and "You\'re late."', (
      tester,
    ) async {
      final g = await _game(tester);
      // A returning player (the UFO story told, no encore this shift):
      // Wave 1 opens on Linda's corner cameo, whose line waits for Alvie.
      g.data.save.discover(YeehawGame.aliensEntry);
      g.debugEncoreRoll = 1;
      g.quitToMenu();
      expect(g.keyArt.value, KeyArtMode.reveal, reason: 'first time: opening');
      g.finishReveal();
      expect(g.keyArt.value, KeyArtMode.menu);
      g.pullUp();
      expect(g.keyArt.value, KeyArtMode.enter);
      expect(g.state, GameState.title, reason: 'the buttons fade first');
      String? late;
      var playingAt = -1.0, backdropAt = -1.0, lateAt = -1.0, lindaAt = -1.0;
      for (var t = 0.0; t < 6; t += 1 / 30) {
        g.update(1 / 30);
        if (playingAt < 0 && g.state == GameState.playing) playingAt = t;
        if (backdropAt < 0 && g.keyArt.value == KeyArtMode.backdrop) {
          backdropAt = t;
        }
        if (g.alvieSays.value == "You're late." && lateAt < 0) {
          late = g.alvieSays.value;
          lateAt = t;
        }
        if (lindaAt < 0 && g.linda.line != null) lindaAt = t;
      }
      // Alvie has the first word; Linda's opener still gets said, after.
      expect(lateAt, inInclusiveRange(0.9, 1.3));
      expect(lindaAt, greaterThan(lateAt + 1));
      expect(playingAt, inInclusiveRange(0.3, 0.6));
      expect(g.wave, 1);
      expect(backdropAt, greaterThan(playingAt + 0.6), reason: 'a fade');
      expect(late, "You're late.");
      expect(
        voiceLines.containsKey("alvie|you're late."),
        isTrue,
        reason: 'voiced',
      );
      expect(File('assets/audio/${Sfx.clockIn.file}.mp3').existsSync(), isTrue);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('a pause right after pulling up keeps "You\'re late."', (
      tester,
    ) async {
      final g = await _game(tester);
      g.quitToMenu();
      g.finishReveal();
      g.pullUp();
      for (var t = 0.0; t < 0.6; t += 1 / 30) {
        g.update(1 / 30);
      }
      expect(g.state, GameState.playing);
      g.pause();
      for (var t = 0.0; t < 3; t += 1 / 30) {
        g.update(1 / 30);
      }
      expect(g.alvieSays.value, isNot("You're late."), reason: 'held');
      g.resume();
      String? late;
      for (var t = 0.0; t < 2; t += 1 / 30) {
        g.update(1 / 30);
        if (g.alvieSays.value == "You're late.") late = g.alvieSays.value;
      }
      expect(late, "You're late.");
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('back on the menu: no opening again, just the painting', (
      tester,
    ) async {
      final g = await _game(tester);
      g.quitToMenu();
      g.finishReveal();
      g.startRun();
      expect(g.keyArt.value, KeyArtMode.backdrop);
      g.quitToMenu();
      expect(g.keyArt.value, KeyArtMode.menu);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('the pickle intro comes first, then the opening', (
      tester,
    ) async {
      final g = await _game(tester);
      g.quitToMenu();
      g.finishReveal();
      g.replayIntro();
      expect(g.state, GameState.intro);
      g.finishIntro();
      expect(g.keyArt.value, KeyArtMode.reveal);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('chapters and the Night Shift leave the same way', (
      tester,
    ) async {
      final g = await _game(tester);
      g.quitToMenu();
      g.finishReveal();
      g.startChapterFromMenu(Chapter.values.first);
      expect(g.keyArt.value, KeyArtMode.enter);
      for (var i = 0; i < 20; i++) {
        g.update(1 / 30);
      }
      expect(g.state, GameState.playing);
      await tester.pump(const Duration(seconds: 5));
    });
  });
}

Future<ui.Image> _keyArt() async {
  final data = await rootBundle.load('assets/images/key_art.jpg');
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
  return (await codec.getNextFrame()).image;
}

Future<YeehawGame> _game(WidgetTester tester) async {
  SoundManager.enabled = false;
  SharedPreferences.setMockInitialValues({
    'yp.hasSeenIntro': true,
    'yp.hasCompletedTutorial': true,
    'yp.runsCompleted': 5,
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
      YeehawGame.ovDaily,
      YeehawGame.ovSecret,
      YeehawGame.ovShiftModifiers,
    ]) {
      g.overlays.addEntry(name, (_, _) => const SizedBox());
    }
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    await g.art.load(g.images, manifest.listAssets());
  });
  expect(GameArt.instance.hasCustom(KeyArt.name), isTrue);
  g.onGameResize(Vector2(390, 844));
  return g;
}

/// The menu in a [playfield] centred in a [window] (as main.dart lays it
/// out), with a notch of [inset].
Future<void> _pumpTitle(
  WidgetTester tester,
  YeehawGame g,
  Size window, {
  Size? playfield,
  double inset = 0,
  bool settle = true,
}) async {
  tester.view.physicalSize = window * 2;
  tester.view.devicePixelRatio = 2;
  tester.view.padding = FakeViewPadding(top: inset * 2);
  addTearDown(tester.view.reset);
  final play = playfield ?? window;
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: SizedBox(
            width: play.width,
            height: play.height,
            child: TitleOverlay(game: g),
          ),
        ),
      ),
    ),
  );
  if (settle) await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 7));
}

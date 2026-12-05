// The main menu's theme: an original loop that plays on the menu only,
// hands over to the game's own music (untouched) when a shift starts, and
// comes back when the player returns to the menu.
import 'dart:io';
import 'dart:typed_data';

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the file', () {
    final bytes = File('assets/audio/bgm_menu.wav').readAsBytesSync();
    final b = ByteData.sublistView(bytes);
    final channels = b.getUint16(22, Endian.little);
    final rate = b.getUint32(24, Endian.little);
    final bits = b.getUint16(34, Endian.little);
    final dataLen = b.getUint32(40, Endian.little);
    final frames = dataLen ~/ (channels * bits ~/ 8);
    double sample(int i) => b.getInt16(44 + i * 2, Endian.little) / 32768;

    test('a 60-90 second, gapless-looping WAV like the other music', () {
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
      expect(channels, 1);
      expect(bits, 16);
      expect(rate, 32000);
      final seconds = frames / rate;
      expect(seconds, inInclusiveRange(60, 90));
    });

    test('moderate volume, no clipping, and a seamless loop point', () {
      var peak = 0.0, sum = 0.0;
      for (var i = 0; i < frames; i++) {
        final v = sample(i);
        if (v.abs() > peak) peak = v.abs();
        sum += v * v;
      }
      final meanSquare = sum / frames; // RMS about 0.13: background level
      expect(peak, lessThan(0.8), reason: 'headroom, never clipped');
      expect(meanSquare, inInclusiveRange(0.08 * 0.08, 0.18 * 0.18));
      // The last sample runs straight into the first: no click on the loop.
      final jump = (sample(frames - 1) - sample(0)).abs();
      expect(jump, lessThan(0.08));
    });

    test('its ownership is written down next to it', () {
      final readme = File('assets/audio/README.txt').readAsStringSync();
      expect(readme, contains('bgm_menu.wav'));
      expect(readme.toLowerCase(), contains('original'));
      final tool = File('tool/audio/generate_audio.py').readAsStringSync();
      expect(tool, contains('def bgm_menu('));
    });
  });

  testWidgets('menu only: the game music takes over for a shift, and the '
      'theme comes back on the menu', (tester) async {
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
      ]) {
        g.overlays.addEntry(name, (_, _) => const SizedBox());
      }
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      await g.art.load(g.images, manifest.listAssets());
    });
    g.onGameResize(Vector2(390, 844));
    g.quitToMenu();
    expect(g.state, GameState.title);
    expect(g.sound.track, SoundManager.menuMusic);

    g.startRun();
    expect(g.sound.track, isNot(SoundManager.menuMusic));
    expect(g.sound.track, SoundManager.musicFile, reason: 'unchanged');

    g.pause();
    expect(g.sound.track, SoundManager.musicFile, reason: 'not on pause');

    g.quitToMenu();
    expect(g.sound.track, SoundManager.menuMusic, reason: 'back on the menu');
  });

  test('the menu theme fades: slower than in-game track changes', () {
    const fade = SoundManager.menuFadeSteps * SoundManager.menuFadeStepMs;
    expect(fade, inInclusiveRange(900, 2000));
  });
}

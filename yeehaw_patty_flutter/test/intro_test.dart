// The pickle intro: a fresh install sees all three cards, in order, then
// the title screen; it never replays by itself, but Settings can replay it.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';
import 'package:yeehaw_patty/ui/intro_overlay.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a fresh install plays the pickle intro, then the title', (
    tester,
  ) async {
    SoundManager.enabled = false;
    SharedPreferences.setMockInitialValues({});
    final data = await GameData.load();
    expect(data.hasSeenIntro, isFalse);
    final game = YeehawGame(data: data);
    for (final name in const [YeehawGame.ovIntro, YeehawGame.ovTitle]) {
      game.overlays.addEntry(name, (_, _) => const SizedBox());
    }
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: IntroOverlay(game: game)),
      ),
    );
    expect(IntroOverlay.cards.first, contains('NO pickles'));
    final seen = <String>[];
    for (var ms = 0; ms < 6000; ms += 100) {
      await tester.pump(const Duration(milliseconds: 100));
      for (final card in IntroOverlay.cards) {
        if (find.text(card).evaluate().isNotEmpty &&
            (seen.isEmpty || seen.last != card)) {
          seen.add(card);
        }
      }
    }
    expect(seen, IntroOverlay.cards, reason: 'every card, in order');
    expect(data.hasSeenIntro, isTrue);
    expect(game.state, GameState.title);
    expect((await GameData.load()).hasSeenIntro, isTrue, reason: 'persisted');

    game.replayIntro();
    expect(game.state, GameState.intro, reason: 'Settings > REPLAY LORE');
  });
}

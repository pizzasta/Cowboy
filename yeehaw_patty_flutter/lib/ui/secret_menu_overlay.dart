import 'package:material_ui/material_ui.dart' hide Badge;

import '../game/game_data.dart';
import '../game/yeehaw_game.dart';
import 'theme.dart';

/// The Secret Menu (5 taps on the title logo). Lists the endings you've found,
/// with cryptic hints for the rest. Don't tell Corporate.
class SecretMenuOverlay extends StatelessWidget {
  const SecretMenuOverlay({super.key, required this.game});
  final YeehawGame game;

  static const hints = {
    Ending.justice: 'Clear Wave 10.',
    Ending.healthy: 'Eat your greens. Three helpings. One run.',
    Ending.alvie: 'He likes chin scratches. Ten of them. Then win.',
    Ending.flawless: "Don't get hit. Don't touch the salad. Win anyway.",
    Ending.corporate: 'Finish the story. Corporate wants a word.',
    Ending.mothership: 'Follow that building.',
  };

  @override
  Widget build(BuildContext context) {
    final data = game.data;
    return OverlayScaffold(
      dim: 0.85,
      child: WoodPanel(
        title: 'SECRET MENU',
        child: ListenableBuilder(
          listenable: data,
          builder: (context, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                "(Don't tell Corporate.)",
                style: YP.body(13, color: YP.gold),
              ),
              const SizedBox(height: 12),
              for (final e in Ending.values)
                // The last ending isn't even listed until the twist is seen.
                if (e != Ending.mothership ||
                    data.endingsSeen.contains(Ending.corporate.name))
                  _endingRow(data, e),
              const SizedBox(height: 4),
              _line(
                "Alvie's Crown",
                data.alvieCrowned ? 'ON HIS HEAD' : 'NOT YET',
              ),
              _line(
                'Perfect Order Badge',
                data.badges.contains(Badge.perfectOrder) ? 'EARNED' : '???',
              ),
              _line(
                'Roadside Collectibles',
                '${Collectible.values.where((c) => data.save.handbookDiscoveries.contains(c.saveId)).length}'
                    ' / ${Collectible.values.length}',
              ),
              _line('Extra Pickles', 'SOLD OUT FOREVER'),
              const SizedBox(height: 14),
              WoodButton(
                'CLOSE',
                onTap: () => game.closeOverlay(YeehawGame.ovSecret),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _endingRow(GameData data, Ending e) {
    final found = data.endingsSeen.contains(e.name);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [YP.parchment, YP.parchmentDark],
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: found ? YP.gold : YP.woodDark, width: 2),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  found ? e.title.toUpperCase() : '???',
                  style: YP.title(15, color: YP.ink).copyWith(shadows: []),
                ),
                const SizedBox(height: 2),
                Text(
                  found ? 'Found it.' : 'Hint: ${hints[e]}',
                  style: YP.body(12, color: YP.ink),
                ),
              ],
            ),
          ),
          if (found)
            GestureDetector(
              onTap: () => game.replayEnding(e),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: YP.woodLight,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: YP.ink, width: 1.5),
                ),
                child: Text('REPLAY', style: YP.title(12, color: Colors.white)),
              ),
            )
          else
            const Icon(Icons.lock, color: Color(0xFF6B6B6B), size: 26),
        ],
      ),
    );
  }

  Widget _line(String item, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(child: Text(item, style: YP.body(13))),
        Text(value, style: YP.title(13, color: YP.gold)),
      ],
    ),
  );
}

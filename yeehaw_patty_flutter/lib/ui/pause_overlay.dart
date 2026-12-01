import 'package:material_ui/material_ui.dart';

import '../game/yeehaw_game.dart';
import 'theme.dart';

class PauseOverlay extends StatelessWidget {
  const PauseOverlay({super.key, required this.game});
  final YeehawGame game;

  @override
  Widget build(BuildContext context) {
    return OverlayScaffold(
      child: WoodPanel(
        title: 'TAKING FIVE',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'The burgers will wait.\nThey have nowhere to be.',
              textAlign: TextAlign.center,
              style: YP.body(15),
            ),
            const SizedBox(height: 18),
            NeonButton('RESUME', onTap: game.resume, width: 240),
            const SizedBox(height: 12),
            WoodButton(
              'SETTINGS',
              icon: Icons.settings,
              onTap: () => game.openOverlay(YeehawGame.ovSettings),
            ),
            const SizedBox(height: 10),
            WoodButton('QUIT TO MENU', onTap: game.quitToMenu),
          ],
        ),
      ),
    );
  }
}

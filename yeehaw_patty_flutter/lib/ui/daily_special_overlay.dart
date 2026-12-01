import 'package:material_ui/material_ui.dart';

import '../game/yeehaw_game.dart';
import 'theme.dart';

/// Today's Special: a chalkboard card with one small challenge per day.
class DailySpecialOverlay extends StatelessWidget {
  const DailySpecialOverlay({super.key, required this.game});
  final YeehawGame game;

  String _resetsIn() {
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    final left = midnight.difference(now);
    return '${left.inHours}h ${left.inMinutes % 60}m';
  }

  @override
  Widget build(BuildContext context) {
    final special = DailySpecial.forDay(DateTime.now());
    return OverlayScaffold(
      child: WoodPanel(
        title: "TODAY'S SPECIAL",
        child: ListenableBuilder(
          listenable: game.data,
          builder: (context, _) {
            final served = game.data.dailyClaimed;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // The chalkboard
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F2A22),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: YP.woodDark, width: 6),
                  ),
                  child: Column(
                    children: [
                      Text(
                        special.title,
                        textAlign: TextAlign.center,
                        style: YP.title(26, color: const Color(0xFFF4F1E6)),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        special.description,
                        textAlign: TextAlign.center,
                        style: YP.body(16, color: const Color(0xFFDDE6DA)),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const ArtImage(
                            'icon_greasy_gold',
                            width: 22,
                            height: 22,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '+${DailySpecial.reward} GREASY GOLD',
                            style: YP.title(16, color: YP.gold),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (served)
                  Transform.rotate(
                    angle: -0.08,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: YP.gold, width: 3),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'SERVED. COME BACK TOMORROW.',
                        style: YP.title(15, color: YP.gold),
                      ),
                    ),
                  )
                else
                  Text(
                    'Complete it during any run. Pays out on the spot.',
                    textAlign: TextAlign.center,
                    style: YP.body(13),
                  ),
                const SizedBox(height: 6),
                Text(
                  'New special in ${_resetsIn()}',
                  style: YP.body(
                    12,
                    color: YP.parchment.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 14),
                if (!served) ...[
                  NeonButton(
                    'ORDER UP',
                    onTap: () {
                      game.closeOverlay(YeehawGame.ovDaily);
                      game.startRun();
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                WoodButton(
                  'CLOSE',
                  onTap: () => game.closeOverlay(YeehawGame.ovDaily),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

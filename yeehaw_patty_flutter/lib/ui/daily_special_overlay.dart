import 'package:material_ui/material_ui.dart';

import '../game/sound_manager.dart';
import '../game/yeehaw_game.dart';
import 'theme.dart';

/// Today's Special: a chalkboard card with one challenge per day (picked per
/// player and date, fully offline). Some build up over the day, some must
/// be done in a single run. Claim the gold here once it's done.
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
    final data = game.data;
    data.ensureDailyChallenge();
    return OverlayScaffold(
      child: WoodPanel(
        title: "TODAY'S SPECIAL",
        child: ListenableBuilder(
          listenable: data,
          builder: (context, _) {
            final claimed = data.dailyClaimed;
            final done = data.dailyComplete;
            final singleRun = data.dailySpecial != null;
            final progress = data.dailyGoal > 0
                ? (data.dailyProgress / data.dailyGoal).clamp(0.0, 1.0)
                : 0.0;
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
                        data.dailyTitle,
                        textAlign: TextAlign.center,
                        style: YP.title(26, color: const Color(0xFFF4F1E6)),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        data.dailyDescription,
                        textAlign: TextAlign.center,
                        style: YP.body(16, color: const Color(0xFFDDE6DA)),
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 10,
                          backgroundColor: const Color(0xFF39463C),
                          color: YP.gold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        singleRun
                            ? (done ? 'DONE' : 'In one run')
                            : '${data.dailyProgress} / ${data.dailyGoal}',
                        style: YP.body(13, color: const Color(0xFFDDE6DA)),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const ArtImage(
                            'icon_greasy_gold',
                            width: 22,
                            height: 22,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '+${data.dailyReward} GREASY GOLD',
                              textAlign: TextAlign.center,
                              style: YP.title(16, color: YP.gold),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (claimed)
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
                if (!claimed && done) ...[
                  NeonButton(
                    'CLAIM',
                    onTap: () {
                      if (data.claimDailyReward()) {
                        game.haptics.success();
                        game.sound.play(Sfx.tipJar);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                ] else if (!claimed) ...[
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

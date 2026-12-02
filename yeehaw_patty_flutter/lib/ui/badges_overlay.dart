import 'package:material_ui/material_ui.dart' hide Badge;

import '../game/game_data.dart';
import '../game/motion.dart';
import '../game/yeehaw_game.dart';
import 'theme.dart';

class BadgesOverlay extends StatelessWidget {
  const BadgesOverlay({super.key, required this.game});
  final YeehawGame game;

  @override
  Widget build(BuildContext context) {
    final data = game.data;
    final reduced =
        MotionPrefs.reduced || MediaQuery.of(context).disableAnimations;
    return OverlayScaffold(
      child: WoodPanel(
        title: 'BADGES',
        child: ListenableBuilder(
          listenable: data,
          builder: (context, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final badge in Badge.values)
                _row(badge, data.badges.contains(badge), reduced),
              const SizedBox(height: 12),
              WoodButton(
                'CLOSE',
                onTap: () => game.closeOverlay(YeehawGame.ovBadges),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(Badge badge, bool earned, bool reduced) {
    final duration = reduced
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: earned ? YP.gold.withValues(alpha: 0.18) : Colors.black26,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: earned ? YP.gold : Colors.black45, width: 2),
      ),
      child: Row(
        children: [
          AnimatedScale(
            scale: earned && !reduced ? 1.05 : 1.0,
            duration: duration,
            curve: Curves.easeOutCubic,
            child: ColorFiltered(
              colorFilter: earned
                  ? const ColorFilter.mode(Colors.transparent, BlendMode.dst)
                  : const ColorFilter.matrix([
                      0.33, 0.33, 0.33, 0, 0, //
                      0.33, 0.33, 0.33, 0, 0, //
                      0.33, 0.33, 0.33, 0, 0, //
                      0, 0, 0, 0.45, 0,
                    ]),
              child: ArtImage(badge.asset, width: 58, height: 58),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  badge.title.toUpperCase(),
                  style: YP.title(16, color: earned ? YP.gold : YP.parchment),
                ),
                const SizedBox(height: 2),
                AnimatedSwitcher(
                  duration: duration,
                  child: Text(
                    earned ? 'EARNED.' : badge.requirement,
                    key: ValueKey(earned),
                    style: YP.body(12, color: earned ? YP.gold : YP.parchment),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

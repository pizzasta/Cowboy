import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../game/motion.dart';
import '../game/tuning.dart';
import '../game/yeehaw_game.dart';
import 'theme.dart';

/// Between waves: a crackling drive-thru speaker offers to Supersize.
class DriveThruGambleOverlay extends StatefulWidget {
  const DriveThruGambleOverlay({super.key, required this.game});
  final YeehawGame game;

  @override
  State<DriveThruGambleOverlay> createState() => _DriveThruGambleOverlayState();
}

class _DriveThruGambleOverlayState extends State<DriveThruGambleOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _crackle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  )..repeat();
  final _rng = math.Random();

  bool _calm(BuildContext context) =>
      MotionPrefs.reduced || MediaQuery.of(context).disableAnimations;

  @override
  void dispose() {
    _crackle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OverlayScaffold(
      dim: 0.62,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _crackle,
            builder: (context, child) => Transform.rotate(
              angle: _calm(context) ? 0 : (_rng.nextDouble() - 0.5) * 0.04,
              child: child,
            ),
            child: const ArtImage('drive_thru_speaker', height: 210),
          ),
          const SizedBox(height: 14),
          AnimatedBuilder(
            animation: _crackle,
            builder: (context, _) {
              final calm = _calm(context);
              final static =
                  !calm &&
                  !widget.game.data.reducedFlashing &&
                  _rng.nextDouble() < 0.12;
              return Transform.translate(
                offset: calm
                    ? Offset.zero
                    : Offset(
                        (_rng.nextDouble() - 0.5) * 4,
                        (_rng.nextDouble() - 0.5) * 2,
                      ),
                child: Opacity(
                  opacity: static ? 0.55 : 1,
                  child: Text(
                    '*kssshh* WANT TO SUPERSIZE\nTHIS NEXT WAVE? *krrk*',
                    textAlign: TextAlign.center,
                    style: YP.title(22, color: Colors.white),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Text(
            'YES: More burgers, faster, ${Tuning.supersizeGold}X Greasy Gold.\nNO: ...fine. Suit yourself.',
            textAlign: TextAlign.center,
            style: YP.body(13, color: Colors.white70),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              NeonButton(
                'YES',
                width: 130,
                fontSize: 26,
                onTap: () => widget.game.answerSupersize(true),
              ),
              const SizedBox(width: 16),
              WoodButton(
                'NO',
                width: 130,
                fontSize: 26,
                onTap: () => widget.game.answerSupersize(false),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

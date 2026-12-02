import 'dart:async';
import 'dart:math' as math;

import 'package:in_app_review/in_app_review.dart';
import 'package:material_ui/material_ui.dart';

import '../game/sound_manager.dart';
import '../game/yeehaw_game.dart';
import 'theme.dart';

/// "The Drive-Thru iPad is just gonna ask you a quick question..."
/// Shown once, after the 4th completed run. 5 STARS opens the official
/// App Store / Google Play review dialog. (No in-game reward for rating,
/// per store rules — Alvie's wet food is purely emotional.)
class RatePromptOverlay extends StatefulWidget {
  const RatePromptOverlay({super.key, required this.game});
  final YeehawGame game;

  @override
  State<RatePromptOverlay> createState() => _RatePromptOverlayState();
}

class _RatePromptOverlayState extends State<RatePromptOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _swivel = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  )..forward();
  String? _reply;
  Timer? _close;

  @override
  void dispose() {
    _swivel.dispose();
    _close?.cancel();
    super.dispose();
  }

  void _finish(String reply, {required bool fiveStars}) {
    if (_reply != null) return;
    final game = widget.game;
    game.data.markRatePromptDone();
    setState(() => _reply = reply);
    if (fiveStars) {
      game.sound.play(Sfx.alvieMeow);
      game.haptics.success();
      final review = InAppReview.instance;
      review
          .isAvailable()
          .then((ok) {
            if (ok) review.requestReview();
          })
          .catchError((Object _) {});
    } else {
      game.haptics.warning();
    }
    _close = Timer(const Duration(milliseconds: 1700), () {
      if (mounted) game.overlays.remove(YeehawGame.ovRate);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.6),
      child: Center(
        child: AnimatedBuilder(
          animation: _swivel,
          builder: (context, child) {
            final t = Curves.easeOutBack.transform(_swivel.value);
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0016)
                ..rotateY((1 - t) * 1.35)
                ..rotateZ(-0.035),
              child: child,
            );
          },
          child: _tablet(),
        ),
      ),
    );
  }

  Widget _tablet() {
    final width = math.min(MediaQuery.sizeOf(context).width - 28, 380.0);
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomCenter,
      children: [
        Container(
          width: width,
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 22),
          decoration: BoxDecoration(
            color: const Color(0xFFF4F4F2),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: const Color(0xFFCFCFCF), width: 2),
            boxShadow: const [
              BoxShadow(
                color: Colors.black87,
                blurRadius: 30,
                offset: Offset(0, 14),
              ),
            ],
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 96),
            decoration: BoxDecoration(
              color: const Color(0xFF22262A),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "IT'S JUST GONNA ASK\nYOU A QUICK QUESTION...",
                  textAlign: TextAlign.center,
                  style: YP.title(18, color: YP.parchment),
                ),
                const SizedBox(height: 18),
                if (_reply == null)
                  Row(
                    children: [
                      Expanded(
                        child: _choice(
                          top: '★★★★★',
                          title: '5 STARS!',
                          sub: '(Feed Alvie 🥫)',
                          colors: const [Color(0xFF5BD14A), Color(0xFF238A1E)],
                          glow: const Color(0xFF63FF4D),
                          onTap: () => _finish(
                            'Alvie thanks you. *purr*',
                            fiveStars: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _choice(
                          top: '[ ]',
                          title: 'NO TIP',
                          sub: '(Alvie will remember this... 🐱)',
                          colors: const [Color(0xFF9A9A9A), Color(0xFF5E5E5E)],
                          glow: Colors.transparent,
                          onTap: () => _finish(
                            'Alvie will remember this.',
                            fiveStars: false,
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 22),
                    child: Text(
                      _reply!,
                      textAlign: TextAlign.center,
                      style: YP.title(20, color: YP.gold),
                    ),
                  ),
              ],
            ),
          ),
        ),
        // Alvie peeking over the bottom of the screen
        const Positioned(bottom: 22, child: ArtImage('alvie_peek', width: 150)),
      ],
    );
  }

  Widget _choice({
    required String top,
    required String title,
    required String sub,
    required List<Color> colors,
    required Color glow,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: colors,
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white24, width: 2),
          boxShadow: [
            BoxShadow(
              color: glow.withValues(alpha: 0.55),
              blurRadius: 18,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Column(
          children: [
            Text(
              top,
              style: const TextStyle(fontSize: 16, color: Color(0xFFFFD24D)),
            ),
            Text(title, style: YP.title(20, color: Colors.white)),
            const SizedBox(height: 2),
            Text(
              sub,
              textAlign: TextAlign.center,
              style: YP.body(11, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

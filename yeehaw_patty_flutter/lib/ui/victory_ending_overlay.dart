import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../game/sound_manager.dart';
import '../game/yeehaw_game.dart';
import 'theme.dart';

/// Wave 10 cleared: "Justice Was Served". Unlocks the Night Shift (endless mode).
/// Tap anywhere to skip straight to the stamp.
class VictoryEndingOverlay extends StatefulWidget {
  const VictoryEndingOverlay({super.key, required this.game});
  final YeehawGame game;

  static const cards = [
    'The Drive-Thru\nsurrendered.',
    'She opened the bag.\nChecked the bun.',
    'No pickles.',
  ];
  static const punchline = 'THEY FORGOT\nTHE RANCH.';

  @override
  State<VictoryEndingOverlay> createState() => _VictoryEndingOverlayState();
}

class _VictoryEndingOverlayState extends State<VictoryEndingOverlay>
    with TickerProviderStateMixin {
  int _card = -1;
  bool _cardVisible = false;
  bool _punchline = false;
  bool _stamp = false;
  bool _buttons = false;
  final List<Timer> _timers = [];
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );
  final _rng = math.Random();

  @override
  void initState() {
    super.initState();
    var t = 600;
    for (var i = 0; i < VictoryEndingOverlay.cards.length; i++) {
      final index = i;
      _at(
        t,
        () => setState(() {
          _card = index;
          _cardVisible = true;
        }),
      );
      if (i < VictoryEndingOverlay.cards.length - 1) {
        _at(t + 1100, () => setState(() => _cardVisible = false));
      }
      t += 1400;
    }
    // "No pickles." lingers... a peaceful Western whistle...
    _at(t - 200, () => widget.game.sound.play(Sfx.westernWhistle));
    t += 2000;
    // Smash cut.
    _at(t, _smashCut);
    _at(t + 1300, _slamStamp);
    _at(t + 1900, () => setState(() => _buttons = true));
  }

  void _at(int ms, VoidCallback action) {
    _timers.add(
      Timer(Duration(milliseconds: ms), () {
        if (mounted) action();
      }),
    );
  }

  void _smashCut() {
    setState(() {
      _cardVisible = false;
      _punchline = true;
    });
    widget.game.sound.play(Sfx.recordScratch);
    widget.game.haptics.bossHit();
    _shake.forward(from: 0);
  }

  void _slamStamp() {
    setState(() => _stamp = true);
    widget.game.sound.play(Sfx.burgerSplat, rate: 0.6);
    widget.game.haptics.bossHit();
    _shake.forward(from: 0);
  }

  void _skip() {
    if (_buttons) return;
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    setState(() {
      _cardVisible = false;
      _punchline = true;
      _stamp = true;
      _buttons = true;
    });
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _skip,
      child: AnimatedBuilder(
        animation: _shake,
        builder: (context, child) {
          final a = (1 - _shake.value) * 14 * (_shake.isAnimating ? 1 : 0);
          return Transform.translate(
            offset: Offset(
              (_rng.nextDouble() - 0.5) * a,
              (_rng.nextDouble() - 0.5) * a,
            ),
            child: child,
          );
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: _punchline
                      ? const [Color(0xFF5A0A06), Color(0xFF120202)]
                      : const [Color(0xFF2A0806), Color(0xFF050101)],
                  radius: 1.1,
                ),
              ),
            ),
            // Story cards
            Center(
              child: AnimatedOpacity(
                opacity: _cardVisible ? 1 : 0,
                duration: const Duration(milliseconds: 450),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    _card >= 0 ? VictoryEndingOverlay.cards[_card] : '',
                    textAlign: TextAlign.center,
                    style: YP.title(36),
                  ),
                ),
              ),
            ),
            // THEY FORGOT THE RANCH.
            if (_punchline)
              Align(
                alignment: const Alignment(0, -0.45),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    VictoryEndingOverlay.punchline,
                    textAlign: TextAlign.center,
                    style: YP.title(46, color: const Color(0xFFFF2A1A)),
                  ),
                ),
              ),
            // NIGHT SHIFT UNLOCKED stamp
            Align(
              alignment: const Alignment(0, 0.15),
              child: AnimatedScale(
                scale: _stamp ? 1 : 3.2,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeIn,
                child: AnimatedOpacity(
                  opacity: _stamp ? 1 : 0,
                  duration: const Duration(milliseconds: 120),
                  child: Transform.rotate(
                    angle: -0.14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8C0A06).withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFFFF4D33),
                          width: 5,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0xAAFF2A1A),
                            blurRadius: 30,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'NIGHT SHIFT\nUNLOCKED',
                            textAlign: TextAlign.center,
                            style: YP.title(38, color: const Color(0xFFFFE0D6)),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'ENDLESS MODE — 2x GOLD',
                            style: YP.title(16, color: YP.gold),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Buttons
            Positioned(
              left: 0,
              right: 0,
              bottom: MediaQuery.paddingOf(context).bottom + 30,
              child: IgnorePointer(
                ignoring: !_buttons,
                child: AnimatedOpacity(
                  opacity: _buttons ? 1 : 0,
                  duration: const Duration(milliseconds: 400),
                  child: Column(
                    children: game.victoryReplay
                        ? [WoodButton('BACK', onTap: game.closeReplayedEnding)]
                        : [
                            NeonButton(
                              'KEEP BLASTING',
                              onTap: game.keepBlasting,
                              width: 280,
                            ),
                            const SizedBox(height: 12),
                            WoodButton(
                              'CASH OUT',
                              width: 280,
                              fontSize: 22,
                              onTap: game.cashOut,
                            ),
                          ],
                  ),
                ),
              ),
            ),
            if (!_buttons)
              Positioned(
                bottom: 30,
                left: 0,
                right: 0,
                child: Text(
                  'tap to skip',
                  textAlign: TextAlign.center,
                  style: YP.body(13, color: Colors.white38),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../game/sound_manager.dart';
import '../game/yeehaw_game.dart';
import 'loading_screen.dart';
import 'theme.dart';

/// First-launch lore: three title cards, a white flash and a gunshot.
/// Tap anywhere to skip. Replayable from Settings.
class IntroOverlay extends StatefulWidget {
  const IntroOverlay({super.key, required this.game});
  final YeehawGame game;

  static const cards = [
    'She asked for\nNO pickles.',
    'They gave her\nextra.',
    'Now the\nDrive-Thru pays.',
  ];

  @override
  State<IntroOverlay> createState() => _IntroOverlayState();
}

class _IntroOverlayState extends State<IntroOverlay> {
  int _card = -1;
  bool _cardVisible = false;
  bool _flash = false;
  bool _done = false;
  final List<Timer> _timers = [];

  @override
  void initState() {
    super.initState();
    widget.game.sound.duckMusic(true);
    var t = 400;
    for (var i = 0; i < IntroOverlay.cards.length; i++) {
      final index = i;
      _at(
        t,
        () => setState(() {
          _card = index;
          _cardVisible = true;
        }),
      );
      _at(t + 1000, () => setState(() => _cardVisible = false));
      t += 1300;
    }
    _at(t, _bang);
  }

  void _at(int ms, VoidCallback action) {
    _timers.add(
      Timer(Duration(milliseconds: ms), () {
        if (mounted && !_done) action();
      }),
    );
  }

  void _bang() {
    setState(() => _flash = true);
    widget.game.sound.play(Sfx.revolver, rate: 0.85);
    widget.game.haptics.bossHit();
    _at(380, _finish);
  }

  void _finish() {
    if (_done) return;
    _done = true;
    for (final t in _timers) {
      t.cancel();
    }
    widget.game.sound.duckMusic(false);
    widget.game.finishIntro();
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                colors: [Color(0xFF3A0A08), Color(0xFF0A0202)],
                radius: 1.1,
              ),
            ),
          ),
          Center(
            child: AnimatedOpacity(
              opacity: _cardVisible ? 1 : 0,
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeInOut,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  _card >= 0 ? IntroOverlay.cards[_card] : '',
                  textAlign: TextAlign.center,
                  style: YP.title(40, color: YP.parchment),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 36,
            left: 0,
            right: 0,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Text(
                    LoadingScreen.photosensitivityWarning,
                    textAlign: TextAlign.center,
                    style: YP.body(11, color: Colors.white60),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'tap to skip',
                  textAlign: TextAlign.center,
                  style: YP.body(13, color: Colors.white38),
                ),
              ],
            ),
          ),
          IgnorePointer(
            child: AnimatedOpacity(
              // Reduced Flashing: a soft warm fade instead of a white strobe.
              opacity: _flash
                  ? (widget.game.data.reducedFlashing ? 0.3 : 1)
                  : 0,
              duration: Duration(
                milliseconds: widget.game.data.reducedFlashing ? 300 : 90,
              ),
              child: Container(
                color: widget.game.data.reducedFlashing
                    ? const Color(0xFFFFE6C0)
                    : Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

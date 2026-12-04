import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../game/sound_manager.dart';
import '../game/motion.dart';
import '../game/yeehaw_game.dart';
import 'share_image.dart';
import 'theme.dart';

/// One ending's script: title cards, then either a smash-cut punchline or a
/// slow pan across an illustration, then a rubber stamp.
class EndingScript {
  const EndingScript({
    required this.cards,
    required this.stamp,
    required this.stampSub,
    this.punchline,
    this.image,
    this.silenceAfterCard,
    this.stampColor = const Color(0xFF8C0A06),
    this.stampText = const Color(0xFFFFE0D6),
    this.background = const [Color(0xFF2A0806), Color(0xFF050101)],
    this.cardColor = YP.parchment,
    this.cardMs = 1400,
  });

  final List<String> cards;
  final String? punchline;
  final String? image;

  /// A beat of dead silence after this card (index), before the next one.
  final int? silenceAfterCard;
  final String stamp;
  final String stampSub;
  final Color stampColor;
  final Color stampText;
  final List<Color> background;
  final Color cardColor;
  final int cardMs;

  static const scripts = {
    // Wave 10 cleared: "Justice Was Served".
    Ending.justice: EndingScript(
      cards: [
        'The Drive-Thru\nsurrendered.',
        'She opened the bag.\nChecked the bun.',
        'No pickles.',
      ],
      punchline: 'THEY FORGOT\nTHE RANCH.',
      stamp: 'NIGHT SHIFT\nUNLOCKED',
      stampSub: 'ENDLESS MODE — 2x GOLD',
    ),
    // Secret joke ending: 3 salads in one run.
    Ending.healthy: EndingScript(
      cards: [
        'Three salads.\nYou did this\nto yourself.',
        'Patty hung up her spurs.\nShe drinks kale\nsmoothies now.',
        'Alvie is deeply\ndisappointed.',
      ],
      image: 'assets/images/ending_healthy.jpg',
      stamp: 'TRAITOR TO THE\nDRIVE-THRU',
      stampSub: 'UNLOCKED: SOGGY LETTUCE WIG',
      background: [Color(0xFF9CC9A8), Color(0xFF2E5A44)],
      cardColor: Color(0xFFF4FFF2),
      cardMs: 2100,
    ),
    // Secret cat ending: clear Wave 10 after petting Alvie 10 times that run.
    Ending.alvie: EndingScript(
      cards: [
        'The Drive-Thru\nsurrendered.',
        'Corporate tried to send\na new manager.',
        'Alvie locked the doors\nfrom the inside.',
        'He owns the franchise now.\nBurgers are free.',
      ],
      image: 'assets/images/ending_alvie.jpg',
      stamp: "ALVIE'S\nDRIVE-THRU",
      stampSub: 'NIGHT SHIFT UNLOCKED · ALVIE CROWNED',
      stampColor: Color(0xFF6A4608),
      stampText: Color(0xFFFFE7A0),
      background: [Color(0xFF3A2410), Color(0xFF0A0603)],
      cardMs: 1900,
    ),
    // True secret ending: Wave 10 with no lives lost and no salads shot.
    Ending.flawless: EndingScript(
      cards: [
        'She opened the bag.\nChecked the bun.\nNo pickles.',
        'Checked the bottom.\nExtra ranch.\nHot fries.',
        'Wait.\nThey actually\ngot it right.',
        'Now what do I do\nwith my Tuesday?',
      ],
      silenceAfterCard: 1,
      image: 'assets/images/ending_flawless.jpg',
      stamp: 'PERFECT\nORDER',
      stampSub: 'NIGHT SHIFT UNLOCKED · GOLD BADGE',
      stampColor: Color(0xFF7A5210),
      stampText: Color(0xFFFFE7A0),
      background: [Color(0xFF3A1A06), Color(0xFF070302)],
      cardMs: 2200,
    ),
    // The extended story's finale: Wave 25 at Corporate Headquarters.
    Ending.corporate: EndingScript(
      cards: [
        'Corporate signed\nthe settlement.',
        'Alvie got his back pay.\nIn coupons.',
        'Linda kept the badge.\nNobody asked.',
        'The aliens have seats\non the board now.',
      ],
      punchline: 'THE PICKLES\nARE STILL OUT THERE.',
      stamp: 'CASE\nCLOSED*',
      stampSub: '*PENDING REVIEW · STORY COMPLETE',
      stampColor: Color(0xFF1F3F6A),
      stampText: Color(0xFFE6F0FF),
      background: [Color(0xFF14233A), Color(0xFF04070C)],
      cardMs: 1900,
    ),
  };
}

/// The ending cutscene for whichever [Ending] the run earned.
/// Tap anywhere to skip straight to the stamp.
class VictoryEndingOverlay extends StatefulWidget {
  const VictoryEndingOverlay({super.key, required this.game});
  final YeehawGame game;

  @override
  State<VictoryEndingOverlay> createState() => _VictoryEndingOverlayState();
}

class _VictoryEndingOverlayState extends State<VictoryEndingOverlay>
    with TickerProviderStateMixin {
  late final EndingScript script = EndingScript.scripts[widget.game.ending]!;
  int _card = -1;
  bool _cardVisible = false;
  bool _punchline = false;
  bool _picture = false;
  bool _stamp = false;
  bool _buttons = false;
  final List<Timer> _timers = [];
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );
  late final AnimationController _pan = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 7000),
  );
  final _rng = math.Random();

  @override
  void initState() {
    super.initState();
    final game = widget.game;
    if (game.ending == Ending.healthy) {
      // The Western music cuts to peaceful spa flutes.
      game.sound.play(Sfx.spaFlutes, volume: 0.8);
    }
    var t = 600;
    for (var i = 0; i < script.cards.length; i++) {
      final index = i;
      _at(
        t,
        () => setState(() {
          _card = index;
          _cardVisible = true;
        }),
      );
      final last = i == script.cards.length - 1;
      if (!last || script.image != null) {
        _at(
          t + script.cardMs - 300,
          () => setState(() => _cardVisible = false),
        );
      }
      t += script.cardMs;
      if (script.silenceAfterCard == i) t += 3000; // ...
    }
    if (script.image == null) {
      // "No pickles." lingers... a peaceful Western whistle... then the smash cut.
      _at(t - 200, () => game.sound.play(Sfx.westernWhistle));
      t += 2000;
      _at(t, _smashCut);
      _at(t + 1300, _slamStamp);
      _at(t + 1900, () => setState(() => _buttons = true));
    } else {
      _at(t, _showPicture);
      _at(t + 3600, _slamStamp);
      _at(t + 4300, () => setState(() => _buttons = true));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final image = script.image;
    if (image != null) precacheImage(AssetImage(image), context);
  }

  void _at(int ms, VoidCallback action) {
    _timers.add(
      Timer(Duration(milliseconds: ms), () {
        if (mounted) action();
      }),
    );
  }

  void _showPicture() {
    setState(() {
      _cardVisible = false;
      _picture = true;
    });
    _pan.forward(from: 0);
    if (widget.game.ending != Ending.healthy) {
      widget.game.sound.play(Sfx.westernWhistle);
    }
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
      _punchline = script.punchline != null;
      _picture = script.image != null;
      _stamp = true;
      _buttons = true;
    });
    if (_picture && !_pan.isAnimating) _pan.forward(from: 0.6);
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _shake.dispose();
    _pan.dispose();
    super.dispose();
  }

  List<Widget> _buttonsFor(YeehawGame game) {
    if (game.victoryReplay) {
      return [WoodButton('BACK', onTap: game.closeReplayedEnding)];
    }
    if (game.ending == Ending.healthy) {
      return [
        WoodButton(
          'SEE RECEIPT',
          width: 280,
          fontSize: 22,
          onTap: game.finishHealthyEnding,
        ),
      ];
    }
    return [
      if (game.killCamPng.value != null) ...[
        KillCamShareButton(png: game.killCamPng.value!, width: 280),
        const SizedBox(height: 10),
      ],
      if (game.ending != Ending.corporate) ...[
        // The original endings are a milestone, not the end of the road.
        NeonButton('CONTINUE THE STORY', onTap: game.continueStory, width: 280),
        const SizedBox(height: 4),
        Text(
          'CHAPTER 5 · THE ROADSIDE MOTEL',
          style: YP.body(12, color: YP.gold),
        ),
        const SizedBox(height: 10),
        WoodButton(
          'NIGHT SHIFT',
          width: 280,
          fontSize: 20,
          onTap: game.keepBlasting,
        ),
      ] else
        NeonButton('NIGHT SHIFT', onTap: game.keepBlasting, width: 280),
      const SizedBox(height: 4),
      Text(
        'WAVE 11+ · THE NEVER-ENDING SHIFT · 2X GOLD',
        style: YP.body(12, color: YP.gold),
      ),
      const SizedBox(height: 10),
      WoodButton('CASH OUT', width: 280, fontSize: 22, onTap: game.cashOut),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final size = MediaQuery.sizeOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _skip,
      child: AnimatedBuilder(
        animation: _shake,
        builder: (context, child) {
          final calm =
              MotionPrefs.reduced || MediaQuery.of(context).disableAnimations;
          final a = _shake.isAnimating
              ? endingShakeAmplitude(
                  _shake.value,
                  screenShake: widget.game.data.screenShakeScale,
                  calm: calm,
                )
              : 0.0;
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
                      : script.background,
                  radius: 1.1,
                ),
              ),
            ),
            // The illustration, panned slowly left to right (Ken Burns).
            if (script.image != null)
              AnimatedOpacity(
                opacity: _picture ? 1 : 0,
                duration: const Duration(milliseconds: 900),
                child: _PannedPicture(
                  image: script.image!,
                  pan: _pan,
                  height: size.height * 0.5,
                ),
              ),
            // Story cards
            Center(
              child: AnimatedOpacity(
                opacity: _cardVisible ? 1 : 0,
                duration: const Duration(milliseconds: 450),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _card >= 0 ? script.cards[_card] : '',
                      textAlign: TextAlign.center,
                      style: YP.title(34, color: script.cardColor),
                    ),
                  ),
                ),
              ),
            ),
            // THEY FORGOT THE RANCH.
            if (_punchline && script.punchline != null)
              Align(
                alignment: const Alignment(0, -0.45),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    script.punchline!,
                    textAlign: TextAlign.center,
                    style: YP.title(46, color: const Color(0xFFFF2A1A)),
                  ),
                ),
              ),
            // The stamp
            Align(
              alignment: Alignment(0, script.image != null ? 0.47 : 0.15),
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
                        color: script.stampColor.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Color.lerp(
                            script.stampColor,
                            Colors.white,
                            0.4,
                          )!,
                          width: 5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: script.stampColor.withValues(alpha: 0.7),
                            blurRadius: 30,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            script.stamp,
                            textAlign: TextAlign.center,
                            style: YP.title(
                              script.image != null ? 29 : 34,
                              color: script.stampText,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            script.stampSub,
                            textAlign: TextAlign.center,
                            style: YP.title(14, color: YP.gold),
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
                  child: Column(children: _buttonsFor(game)),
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

/// A wide illustration shown at [height], sliding left-to-right as [pan] runs.
class _PannedPicture extends StatelessWidget {
  const _PannedPicture({
    required this.image,
    required this.pan,
    required this.height,
  });

  final String image;
  final Animation<double> pan;
  final double height;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        // Illustrations are 2752x1536 (16:9-ish).
        final width = height * 2752 / 1536;
        final overflow = math.max(0.0, width - box.maxWidth);
        return Align(
          alignment: const Alignment(0, -0.55),
          child: SizedBox(
            width: box.maxWidth,
            height: height,
            child: ClipRect(
              child: AnimatedBuilder(
                animation: pan,
                builder: (context, child) {
                  final t = Curves.easeInOut.transform(pan.value);
                  return OverflowBox(
                    alignment: Alignment.topLeft,
                    minWidth: width,
                    maxWidth: width,
                    child: Transform.translate(
                      offset: Offset(-overflow * t, 0),
                      child: child,
                    ),
                  );
                },
                child: Image.asset(
                  image,
                  width: width,
                  height: height,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Camera shake for the ending's smash cut, in pixels. Follows the Screen
/// Shake slider and Reduced Motion. (No-Shake Mode is about shaking the
/// phone to unclog, not the camera, so it deliberately has no effect here.)
double endingShakeAmplitude(
  double progress, {
  required double screenShake,
  required bool calm,
}) => calm ? 0 : (1 - progress) * 14 * screenShake;

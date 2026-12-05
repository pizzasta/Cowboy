import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../game/banter.dart';
import '../game/motion.dart';
import '../game/sound_manager.dart';
import '../game/yeehaw_game.dart';
import 'theme.dart';
import 'victory_ending_overlay.dart' show endingShakeAmplitude;

/// The two story endings that are played as shots rather than title cards:
///
/// * [Ending.corporate] (Wave 25): "Linda Was Corporate". The quiet
///   building, the executive office, the desk, the button, the liftoff and
///   the smallest alien who nearly misses it.
/// * [Ending.mothership] (Wave 30): the containment reveal, "YEEHAW PATTY
///   WILL RETURN.", the credits, the blinking cheeseburger, the credits
///   again.
///
/// Spoken lines are captioned, one at a time; each waits for the last.
/// Tap anywhere to skip to the buttons.
class TwistEndingOverlay extends StatefulWidget {
  const TwistEndingOverlay({super.key, required this.game});
  final YeehawGame game;

  /// Endings this overlay plays (the rest use [VictoryEndingOverlay]).
  static bool plays(Ending e) =>
      e == Ending.corporate || e == Ending.mothership;

  @override
  State<TwistEndingOverlay> createState() => _TwistEndingOverlayState();
}

enum _Shot {
  card,
  desk,
  liftoff,
  containment,
  black,
  credits,
  postCredits,
  end,
}

class _TwistEndingOverlayState extends State<TwistEndingOverlay>
    with TickerProviderStateMixin {
  YeehawGame get game => widget.game;
  bool get _corporate => game.ending == Ending.corporate;

  _Shot _shot = _Shot.card;
  String _card = '';
  bool _cardVisible = false;
  BanterLine? _caption;
  int _postFrame = 0;
  bool _skipped = false;
  final _rng = math.Random();

  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  late final AnimationController _pan = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 9000),
  );
  late final AnimationController _launch = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 7200),
  );
  late final AnimationController _roll = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 9000),
  );

  bool get _calm =>
      MotionPrefs.reduced ||
      (mounted && MediaQuery.of(context).disableAnimations);

  @override
  void initState() {
    super.initState();
    game.sound.stopMusic();
    unawaited(_corporate ? _playCorporate() : _playMothership());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final a
        in _corporate
            ? const [
                'assets/images/ending_linda_desk.webp',
                'assets/images/liftoff_sky.webp',
                'assets/images/liftoff_tower.webp',
              ]
            : const [
                'assets/images/story_containment.webp',
                'assets/images/postcredits_0.webp',
                'assets/images/postcredits_1.webp',
                'assets/images/postcredits_2.webp',
              ]) {
      precacheImage(AssetImage(a), context);
    }
  }

  // ---- the running order ---------------------------------------------------

  Future<void> _wait(int ms) async {
    if (_skipped) return;
    await Future<void>.delayed(Duration(milliseconds: ms));
  }

  bool get _gone => _skipped || !mounted;

  Future<void> _showCard(String text, {int ms = 2400}) async {
    if (_gone) return;
    setState(() {
      _shot = _Shot.card;
      _card = text;
      _cardVisible = true;
    });
    await _wait(ms - 400);
    if (_gone) return;
    setState(() => _cardVisible = false);
    await _wait(450);
  }

  /// Plays [line] with its caption and waits until it has been said.
  Future<void> _say(BanterLine line) async {
    if (_gone) return;
    setState(() => _caption = line);
    final voiced = game.speakCutsceneLine(line);
    // Long enough to read even without sound.
    final read = 0.9 + line.text.length * 0.055;
    await _wait((math.max(voiced + 0.35, read) * 1000).round());
    if (_gone) return;
    setState(() => _caption = null);
    await _wait(250);
  }

  void _jolt({bool big = false}) {
    game.haptics.bossHit();
    if (!_calm) _shake.forward(from: big ? 0 : 0.4);
  }

  Future<void> _playCorporate() async {
    final lines = YeehawGame.cutsceneLines('corporate');
    await _wait(500);
    await _showCard('The building\nwent quiet.', ms: 2600);
    await _showCard(
      'Patty celebrated.\nThe aliens cheered.\n'
      'Alvie calculated\nhis unpaid wages.',
      ms: 3600,
    );
    if (_gone) return;
    game.sound.play(Sfx.radioClick, volume: 0.9); // a key in a lock
    await _showCard('Linda unlocked\nthe executive office.', ms: 2800);
    if (_gone) return;

    // The desk. The camera pans while she talks.
    setState(() => _shot = _Shot.desk);
    unawaited(_pan.forward(from: 0));
    await _wait(900);
    await _say(lines[0]); // Linda...?
    await _say(lines[1]); // YOU'RE ALL GETTING WRITTEN UP.
    await _wait(2200); // the photos, the folders, the pickle
    await _say(lines[2]); // I KNEW accounting was corrupt.
    if (_gone) return;

    await _showCard('Linda pressed a button\nunder the desk.', ms: 2600);
    if (_gone) return;

    // Liftoff, and the smallest alien.
    setState(() => _shot = _Shot.liftoff);
    game.sound.play(Sfx.ufo, volume: 0.9);
    _jolt(big: true);
    unawaited(_launch.forward(from: 0));
    await _wait(2400);
    if (_gone) return;
    game.sound.play(Sfx.thud, volume: 0.7); // the trip
    await _wait(2000);
    if (_gone) return;
    game.sound.play(Sfx.whoosh);
    _jolt();
    await _wait(3000);
    if (_gone) return;

    setState(() => _shot = _Shot.black);
    game.sound.play(Sfx.recordScratch);
    await _wait(1400);
    _finish();
  }

  Future<void> _playMothership() async {
    final lines = YeehawGame.cutsceneLines('mothership');
    await _wait(500);
    await _showCard('The Final Pickle\nwent down.', ms: 2600);
    if (_gone) return;
    setState(() => _shot = _Shot.containment);
    game.sound.play(Sfx.glassBreak, volume: 0.6);
    await _wait(900);
    for (final l in lines) {
      await _say(l);
    }
    if (_gone) return;

    setState(() => _shot = _Shot.black);
    game.sound.play(Sfx.recordScratch);
    await _wait(3600);
    if (_gone) return;

    setState(() => _shot = _Shot.credits);
    game.sound.play(Sfx.westernWhistle);
    unawaited(_roll.forward(from: 0));
    await _wait(9400);
    if (_gone) return;

    // After the credits: the drive-thru. A cheeseburger. It blinks.
    setState(() {
      _shot = _Shot.postCredits;
      _postFrame = 0;
    });
    game.sound.play(Sfx.chew, volume: 0.8);
    await _wait(2600);
    if (_gone) return;
    setState(() => _postFrame = 1);
    await _wait(220);
    if (_gone) return;
    setState(() => _postFrame = 0);
    await _wait(700);
    if (_gone) return;
    setState(() => _postFrame = 2);
    game.sound.play(Sfx.pickleTaunt, volume: 0.6);
    await _wait(900);
    await _say(YeehawGame.cutsceneLines('credits').single);
    if (_gone) return;
    setState(() => _shot = _Shot.black);
    await _wait(500);
    _finish();
  }

  void _finish() {
    if (!mounted) return;
    setState(() {
      _shot = _Shot.end;
      _caption = null;
      _cardVisible = false;
    });
    if (!_corporate) _roll.repeat(); // and cut to the credits again
    game.sound.play(Sfx.burgerSplat, rate: 0.6);
    _jolt();
  }

  void _skip() {
    if (_shot == _Shot.end) return;
    _skipped = true;
    game.voice.stop();
    _finish();
  }

  @override
  void dispose() {
    _skipped = true;
    game.voice.stop();
    _shake.dispose();
    _pan.dispose();
    _launch.dispose();
    _roll.dispose();
    super.dispose();
  }

  // ---- the shots -----------------------------------------------------------

  Widget _cover(String asset) => Image.asset(
    asset,
    fit: BoxFit.cover,
    width: double.infinity,
    height: double.infinity,
    gaplessPlayback: true,
  );

  Widget _shotView(Size size) => switch (_shot) {
    _Shot.card || _Shot.black => const SizedBox.shrink(),
    _Shot.desk => _Desk(pan: _pan),
    _Shot.liftoff => _Liftoff(launch: _launch, calm: _calm),
    _Shot.containment => _cover('assets/images/story_containment.webp'),
    _Shot.credits => _Credits(roll: _roll),
    _Shot.postCredits => _cover('assets/images/postcredits_$_postFrame.webp'),
    _Shot.end =>
      _corporate ? const SizedBox.shrink() : _Credits(roll: _roll, dim: true),
  };

  List<Widget> _buttons() {
    if (game.victoryReplay) {
      return [WoodButton('BACK', onTap: game.closeReplayedEnding)];
    }
    return [
      if (_corporate) ...[
        NeonButton(
          'FOLLOW THAT BUILDING',
          onTap: game.continueStory,
          width: 280,
        ),
        const SizedBox(height: 4),
        Text(
          'CHAPTER 10 · AREA 58: THE MOTHERSHIP',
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
        'THE NEVER-ENDING SHIFT · 2X GOLD',
        style: YP.body(12, color: YP.gold),
      ),
      const SizedBox(height: 10),
      WoodButton('CASH OUT', width: 280, fontSize: 22, onTap: game.cashOut),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final end = _shot == _Shot.end;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _skip,
      child: AnimatedBuilder(
        animation: _shake,
        builder: (context, child) {
          final a = _shake.isAnimating
              ? endingShakeAmplitude(
                  _shake.value,
                  screenShake: game.data.screenShakeScale,
                  calm: _calm,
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
            const ColoredBox(color: Colors.black),
            AnimatedSwitcher(
              duration: Duration(milliseconds: _shot == _Shot.black ? 80 : 500),
              child: KeyedSubtree(
                key: ValueKey(
                  _shot == _Shot.postCredits ? _Shot.postCredits : _shot,
                ),
                child: _shotView(size),
              ),
            ),
            // Title cards
            Center(
              child: AnimatedOpacity(
                opacity: _cardVisible && _shot == _Shot.card ? 1 : 0,
                duration: const Duration(milliseconds: 400),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _card,
                      textAlign: TextAlign.center,
                      style: YP.title(32, color: YP.parchment),
                    ),
                  ),
                ),
              ),
            ),
            // The cut to black
            if (!_corporate && _shot == _Shot.black && _postFrame == 0)
              Center(
                child: Text(
                  'YEEHAW PATTY\nWILL RETURN.',
                  textAlign: TextAlign.center,
                  style: YP.title(40, color: YP.gold),
                ),
              ),
            // Captions: who is talking, and what they said.
            if (_caption != null)
              Positioned(
                left: 16,
                right: 16,
                bottom: MediaQuery.paddingOf(context).bottom + 40,
                child: _Caption(line: _caption!),
              ),
            if (end)
              Align(
                alignment: const Alignment(0, -0.42),
                child: _Stamp(corporate: _corporate),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: MediaQuery.paddingOf(context).bottom + 30,
              child: IgnorePointer(
                ignoring: !end,
                child: AnimatedOpacity(
                  opacity: end ? 1 : 0,
                  duration: const Duration(milliseconds: 500),
                  child: Column(children: _buttons()),
                ),
              ),
            ),
            if (!end)
              Positioned(
                top: MediaQuery.paddingOf(context).top + 10,
                right: 16,
                child: Text(
                  'tap to skip',
                  style: YP.body(13, color: Colors.white54),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption({required this.line});
  final BanterLine line;

  @override
  Widget build(BuildContext context) {
    final who = switch (line.speaker) {
      Speaker.patty => 'PATTY',
      Speaker.alvie => 'ALVIE',
      Speaker.linda => 'LINDA',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: YP.gold.withValues(alpha: 0.7), width: 1.5),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$who  ',
              style: YP.title(15, color: YP.gold),
            ),
            TextSpan(
              text: line.text,
              style: YP.body(18, color: Colors.white),
            ),
          ],
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

/// Linda's desk, panned left to right: the blueprints, the UFO photos, the
/// two employee files, the framed handshake, and one classified pickle.
class _Desk extends StatelessWidget {
  const _Desk({required this.pan});
  final Animation<double> pan;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final height = box.maxHeight * 0.62;
        final width = height * 2064 / 1152;
        final overflow = math.max(0.0, width - box.maxWidth);
        return Container(
          color: const Color(0xFF1B1410),
          alignment: const Alignment(0, -0.35),
          child: SizedBox(
            width: box.maxWidth,
            height: height,
            child: ClipRect(
              child: AnimatedBuilder(
                animation: pan,
                builder: (context, child) => OverflowBox(
                  alignment: Alignment.topLeft,
                  minWidth: width,
                  maxWidth: width,
                  child: Transform.translate(
                    offset: Offset(
                      -overflow * Curves.easeInOut.transform(pan.value),
                      0,
                    ),
                    child: child,
                  ),
                ),
                child: Image.asset(
                  'assets/images/ending_linda_desk.webp',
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

/// The corporate building lifts off. Before it is gone, the smallest alien
/// runs for it, trips, gets up, and makes it through the door just in time.
class _Liftoff extends StatelessWidget {
  const _Liftoff({required this.launch, required this.calm});
  final Animation<double> launch;
  final bool calm;

  // The running order, as fractions of the shot.
  static const _runFrom = 0.08, _trip = 0.30, _getUp = 0.42, _inside = 0.58;

  /// Where the door's sill is in liftoff_tower.png (980 px tall).
  static const _doorBottom = 860 / 980;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final towerW = math.min(w * 0.62, 340.0);
        final towerH = towerW * 980 / 460;
        final ground = h * 0.86;
        return AnimatedBuilder(
          animation: launch,
          builder: (context, _) {
            final t = launch.value;
            // A slow hover while the alien runs, then up and away.
            final hover = Curves.easeOut.transform((t / _inside).clamp(0, 1));
            final away = Curves.easeIn.transform(
              ((t - _inside) / (1 - _inside)).clamp(0, 1),
            );
            final lift = hover * 18 + away * (ground + 40);
            final wobble = calm ? 0.0 : math.sin(t * 90) * (1 - away) * 2.5;
            final towerLeft = (w - towerW) / 2 + wobble;
            final towerTop = ground - towerH - lift;
            final flicker = calm ? 1.0 : 0.85 + 0.15 * math.sin(t * 160);

            // The smallest alien: runs in from the left, trips just short
            // of the building, gets up, and jumps for the door (which is
            // up above the thrusters) as it starts to rise.
            final alienH = math.max(52.0, towerW * 0.2);
            final doorCenter = w / 2 + wobble;
            final doorBottom = towerTop + towerH * _doorBottom;
            final stumbleX = towerLeft - alienH * 1.1;
            String frame;
            double cx; // the alien's centre
            double y = ground - alienH;
            double opacity = 1;
            if (t < _runFrom) {
              frame = 'alien_walk';
              cx = -alienH;
            } else if (t < _trip) {
              frame = 'alien_walk';
              final p = (t - _runFrom) / (_trip - _runFrom);
              cx = -alienH + p * (stumbleX + alienH);
              if (!calm) y -= (math.sin(p * math.pi * 10)).abs() * 5;
            } else if (t < _getUp) {
              frame = t < (_trip + _getUp) / 2 ? 'alien_trip' : 'alien_tumble';
              cx = stumbleX;
            } else if (t < _getUp + 0.04) {
              frame = 'alien_getup';
              cx = stumbleX;
            } else if (t < _inside) {
              frame = 'alien_walk';
              final p = (t - _getUp - 0.04) / (_inside - _getUp - 0.04);
              cx = stumbleX + (doorCenter - stumbleX) * p;
              // A run, then one big leap up into the doorway.
              final from = ground - alienH, to = doorBottom - alienH;
              final arc = calm ? 0.0 : math.sin(p * math.pi) * alienH * 0.9;
              y = from + (to - from) * Curves.easeIn.transform(p) - arc;
              opacity = p > 0.92 ? (1 - p) / 0.08 : 1;
            } else {
              frame = 'alien_walk';
              cx = doorCenter;
              opacity = 0; // made it. Barely.
            }
            final ratio = switch (frame) {
              'alien_trip' => 89 / 128,
              'alien_tumble' => 95 / 128,
              'alien_getup' => 114 / 128,
              _ => 69 / 128,
            };
            final x = cx - alienH * ratio / 2;

            return Stack(
              children: [
                Positioned.fill(
                  child: Image.asset(
                    'assets/images/liftoff_sky.webp',
                    fit: BoxFit.cover,
                  ),
                ),
                // Thruster flame under the building.
                Positioned(
                  left: towerLeft,
                  top: towerTop + towerH - towerW * 0.12,
                  width: towerW,
                  height: towerW * 360 / 460 * (0.3 + 0.7 * away) * flicker,
                  child: Opacity(
                    opacity: hover.clamp(0, 1).toDouble(),
                    child: Image.asset(
                      'assets/images/liftoff_flame.webp',
                      fit: BoxFit.fill,
                    ),
                  ),
                ),
                Positioned(
                  left: towerLeft,
                  top: towerTop,
                  width: towerW,
                  height: towerH,
                  child: Image.asset('assets/images/liftoff_tower.webp'),
                ),
                Positioned(
                  left: x,
                  top: y,
                  height: alienH,
                  child: Opacity(
                    opacity: opacity,
                    child: Image.asset(
                      'assets/images/$frame.webp',
                      height: alienH,
                      gaplessPlayback: true,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _Credits extends StatelessWidget {
  const _Credits({required this.roll, this.dim = false});
  final Animation<double> roll;
  final bool dim;

  static const _rows = [
    ('YEEHAW PATTY', ''),
    ('PATTY', 'Herself'),
    ('ALVIE', 'Unpaid'),
    ('LINDA', 'Chief Executive Officer'),
    ('THE ALIENS', 'Middle Management'),
    ('THE SMALLEST ALIEN', 'Made It'),
    ('THE FINAL PICKLE', 'Contained'),
    ('THE BURGER ARMY', 'Off The Clock'),
    ('RANCH', 'On The Side'),
    ('', 'Thanks for playing.'),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final rows = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (role, name) in _rows) ...[
              if (role.isNotEmpty)
                Text(
                  role,
                  textAlign: TextAlign.center,
                  style: YP.title(
                    role == 'YEEHAW PATTY' ? 36 : 20,
                    color: YP.gold,
                  ),
                ),
              if (name.isNotEmpty)
                Text(
                  name,
                  textAlign: TextAlign.center,
                  style: YP.body(17, color: Colors.white),
                ),
              const SizedBox(height: 28),
            ],
          ],
        );
        return ColoredBox(
          color: Colors.black,
          child: Opacity(
            opacity: dim ? 0.4 : 1,
            child: ClipRect(
              child: AnimatedBuilder(
                animation: roll,
                builder: (context, child) => OverflowBox(
                  alignment: Alignment.topCenter,
                  maxHeight: double.infinity,
                  child: Transform.translate(
                    offset: Offset(0, box.maxHeight * (1 - roll.value * 1.9)),
                    child: child,
                  ),
                ),
                child: SizedBox(width: box.maxWidth, child: rows),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp({required this.corporate});
  final bool corporate;

  @override
  Widget build(BuildContext context) {
    final color = corporate ? const Color(0xFF1F3F6A) : const Color(0xFF2E7A3A);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 3.0, end: 1.0),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeIn,
      builder: (context, s, child) => Transform.scale(scale: s, child: child),
      child: Transform.rotate(
        angle: -0.12,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: Color.lerp(color, Colors.white, 0.4)!,
              width: 5,
            ),
            boxShadow: [
              BoxShadow(color: color.withValues(alpha: 0.7), blurRadius: 30),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                corporate ? 'LINDA WAS\nCORPORATE' : 'THE FINAL\nPICKLE',
                textAlign: TextAlign.center,
                style: YP.title(32, color: const Color(0xFFE6F0FF)),
              ),
              const SizedBox(height: 4),
              Text(
                corporate
                    ? 'SECRET ENDING · SHE SIGNS THE PAYCHECKS'
                    : 'STORY COMPLETE · (FOR NOW)',
                textAlign: TextAlign.center,
                style: YP.title(13, color: YP.gold),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

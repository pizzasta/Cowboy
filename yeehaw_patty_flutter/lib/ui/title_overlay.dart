import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../game/game_data.dart';
import '../game/motion.dart';
import '../game/sound_manager.dart';
import '../game/sprite_loader.dart';
import '../game/yeehaw_game.dart';
import 'theme.dart';

/// The main menu, written over the title painting (lib/ui/key_art_stage.dart
/// paints it under the playfield). The painting supplies Patty's portrait;
/// every word and button here is real text, laid out to sit just below the
/// portrait on any screen. On launch it plays the opening with the painting.
class TitleOverlay extends StatefulWidget {
  const TitleOverlay({super.key, required this.game});
  final YeehawGame game;

  static const title = 'YEEHAW PATTY';
  static const subtitle = 'COWGIRL vs. CHEESEBURGER';
  static const tagline = 'Breakfast menu ends at 10:30. She does not care.';

  static const tips = [
    'Pro Tip: Salads are a trap. Just like in real life.',
    'If your Ketchup Cannon clogs, shake your phone. Do not throw it at the wall.',
    'Alvie the Cat is legally the manager of this Drive-Thru.',
    'The Triple-Decker Boss fears only one thing: rapid thumb tapping.',
    'No actual cheeseburgers were harmed. They had it coming.',
    'Burgers that stick their pickle out at you deserve what happens next.',
    'The Double Bacon Melt is wrapped in foil. Foil is not armor. Mostly.',
    'If a takeout box flies by, it is not a gift.',
    'Alvie accepts pets as payment.',
    "Today's Special changes at midnight. Like a pumpkin, but greasier.",
  ];

  /// Time-of-day flavor for the menu board, by local [hour].
  static String? flavorFor(int hour) {
    if (hour >= 22 || hour < 4) {
      return 'NIGHT SHIFT HOURS. The fryer never sleeps. Neither does she.';
    }
    if (hour >= 5 && hour < 10) {
      return 'Breakfast menu ends at 10:30. She does not care.';
    }
    return null;
  }

  static bool isNight(int hour) => hour >= 22 || hour < 4;

  /// The title's font size for a column [width] and screen [height], with
  /// the subtitle at 60% of it; both fit on one line.
  static double titleSize(double width, double height) {
    double fit(String text, double fraction) {
      final probe = TextPainter(
        text: TextSpan(text: text, style: _titleStyle(100)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      return 100 * width / probe.width / fraction;
    }

    final cap = (height * 0.062).clamp(30.0, 66.0);
    return math.min(cap, math.min(fit(title, 1), fit(subtitle, 0.6)));
  }

  static TextStyle _titleStyle(double size) => TextStyle(
    fontFamily: YP.western,
    fontSize: size,
    height: 1.05,
    letterSpacing: size * 0.02,
  );

  @override
  State<TitleOverlay> createState() => _TitleOverlayState();
}

/// Antique gold, and the cream of the subtitle.
const _gold = Color(0xFFD9AE4E);
const _goldLight = Color(0xFFF2D58A);
const _goldDeep = Color(0xFFA8782A);
const _cream = Color(0xFFF5E7C6);
const _outline = Color(0xFF2A1507);

class _TitleOverlayState extends State<TitleOverlay>
    with TickerProviderStateMixin {
  late int _tip = math.Random().nextInt(TitleOverlay.tips.length);
  Timer? _tipTimer;
  int _logoTaps = 0;
  DateTime _lastLogoTap = DateTime(0);

  /// The opening's clock (it drives the painting's too).
  AnimationController? _reveal;
  KeyArtTimeline _timeline = KeyArtTimeline.normal;
  bool _reduced = false;

  YeehawGame get game => widget.game;
  KeyArtMode get _mode => game.keyArt.value;

  @override
  void initState() {
    super.initState();
    // Rotate the deadpan tips every few seconds.
    _tipTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (mounted) setState(() => _tip = (_tip + 1) % TitleOverlay.tips.length);
    });
    game.keyArt.addListener(_onMode);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MotionPrefs.reduced || MediaQuery.of(context).disableAnimations;
    if (_mode == KeyArtMode.reveal && _reveal == null) _startReveal();
  }

  void _startReveal() {
    _reveal?.dispose();
    _timeline = KeyArtTimeline.of(reduced: _reduced);
    final length = _timeline.length;
    game.revealClock.value = 0;
    _reveal =
        AnimationController(
            vsync: this,
            duration: Duration(milliseconds: (length * 1000).round()),
          )
          ..addListener(() => game.revealClock.value = _reveal!.value * length)
          ..addStatusListener((s) {
            if (s == AnimationStatus.completed) game.finishReveal();
          })
          ..forward();
  }

  void _onMode() {
    if (!mounted) return;
    if (_mode == KeyArtMode.reveal && !(_reveal?.isAnimating ?? false)) {
      _startReveal(); // the pickle intro, replayed: the opening again
    } else if (_mode != KeyArtMode.reveal && (_reveal?.isAnimating ?? false)) {
      _reveal!.stop(); // skipped: straight to the menu
      game.revealClock.value = _timeline.length;
    }
    setState(() {});
  }

  @override
  void dispose() {
    _tipTimer?.cancel();
    game.keyArt.removeListener(_onMode);
    _reveal?.dispose();
    super.dispose();
  }

  /// Five quick taps on the logo open the Secret Menu.
  void _tapLogo() {
    final now = DateTime.now();
    _logoTaps = now.difference(_lastLogoTap).inMilliseconds < 700
        ? _logoTaps + 1
        : 1;
    _lastLogoTap = now;
    if (_logoTaps >= 5) {
      _logoTaps = 0;
      game.openSecretMenu();
    }
  }

  /// How far along each part of the opening is (1: in place).
  double _part(double Function(double) phase) =>
      _mode == KeyArtMode.reveal ? phase(game.revealClock.value) : 1;

  @override
  Widget build(BuildContext context) {
    final revealing = _mode == KeyArtMode.reveal;
    final leaving = _mode == KeyArtMode.enter;
    final content = ValueListenableBuilder<double>(
      valueListenable: game.revealClock,
      builder: (context, _, _) => LayoutBuilder(builder: _layout),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        // Leaving for the drive-thru: the whole menu steps aside.
        AnimatedOpacity(
          opacity: leaving ? 0 : 1,
          duration: Duration(milliseconds: _reduced ? 200 : 350),
          curve: Curves.easeOut,
          child: IgnorePointer(ignoring: leaving, child: content),
        ),
        // The opening: one tap anywhere skips it.
        if (revealing)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: game.finishReveal,
              child: Semantics(
                button: true,
                label: 'Skip the opening',
                child: const SizedBox.expand(),
              ),
            ),
          ),
        _toast(context),
      ],
    );
  }

  Widget _layout(BuildContext context, BoxConstraints box) {
    final data = game.data;
    final hour = game.clockHour();
    final night = TitleOverlay.isNight(hour);
    final window = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final width = math.min(box.maxWidth - 32, 380.0);
    final painted = GameArt.instance.hasCustom(KeyArt.name);

    // Patty's portrait, where the painting put it (in this playfield).
    // (The shade that keeps the words readable is painted with the
    // painting, across the whole window: lib/ui/key_art_stage.dart.)
    Rect? ring;
    double? pattyTop;
    if (painted) {
      final p = KeyArt.place(window, topInset: pad.top);
      ring = p.medallion.shift(Offset(-(window.width - box.maxWidth) / 2, 0));
      pattyTop = p.mapRect(KeyArt.patty).top;
    }
    final size = TitleOverlay.titleSize(width, box.maxHeight);
    final top = ring != null ? ring.bottom + size * 0.12 : pad.top + 24;
    // Tighter buttons when the full set would cover Patty in the painting.
    final room = (pattyTop ?? box.maxHeight) - top - (size * 2 + 30);
    final compact = box.maxHeight < 700 || room < 330;

    final titleIn = _part(_timeline.title);
    final subIn = _part(_timeline.subtitle);
    final tagIn = _part(_timeline.tagline);
    final controlsIn = _part(_timeline.controls);
    final rise = _reduced ? 0.0 : 10.0;
    Widget appear(double k, Widget child) => Opacity(
      opacity: k,
      child: Transform.translate(
        offset: Offset(0, rise * (1 - k)),
        child: child,
      ),
    );

    return Stack(
      children: [
        if (ring != null)
          Positioned.fromRect(
            rect: ring,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _tapLogo,
              child: const SizedBox.expand(),
            ),
          ),
        Positioned.fill(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16, top, 16, pad.bottom + 16),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: width),
                child: ListenableBuilder(
                  listenable: data,
                  builder: (context, _) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _tapLogo,
                        child: Column(
                          children: [
                            appear(
                              titleIn,
                              _Lettering(
                                TitleOverlay.title,
                                size: size,
                                fill: const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [_goldLight, _gold, _goldDeep],
                                  stops: [0, 0.55, 1],
                                ),
                                outline: size * 0.07,
                              ),
                            ),
                            SizedBox(height: size * 0.08),
                            appear(
                              subIn,
                              _Lettering(
                                TitleOverlay.subtitle,
                                size: size * 0.6,
                                fill: const LinearGradient(
                                  colors: [_cream, _cream],
                                ),
                                outline: size * 0.6 * 0.08,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: size * 0.22),
                      appear(
                        tagIn,
                        Text(
                          TitleOverlay.tagline,
                          textAlign: TextAlign.center,
                          style: _shadowed(
                            YP.body(
                              (size * 0.33).clamp(13.0, 17.0),
                              color: _cream.withValues(alpha: 0.92),
                            ),
                          ),
                        ),
                      ),
                      if (night)
                        appear(
                          tagIn,
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              TitleOverlay.flavorFor(hour)!,
                              textAlign: TextAlign.center,
                              style: _shadowed(
                                YP.body(12, color: const Color(0xFFFF9AE0)),
                              ),
                            ),
                          ),
                        ),
                      SizedBox(height: compact ? 12 : 18),
                      IgnorePointer(
                        ignoring: controlsIn < 1,
                        child: appear(controlsIn, _controls(data, compact)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _controls(GameData data, bool compact) {
    final chapters = data.chapterReached.number > 1;
    final nightShift = data.hasUnlockedNightShift;
    final gap = SizedBox(height: compact ? 8 : 10, width: 10);
    final h = compact ? 44.0 : 48.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _statsCard(data, showTip: !compact),
        SizedBox(height: compact ? 8 : 14),
        _PrimaryButton(
          'PULL UP TO THE WINDOW',
          height: compact ? 50 : 58,
          onTap: game.pullUp,
        ),
        if (chapters || nightShift) ...[
          gap,
          Row(
            children: [
              if (chapters)
                Expanded(
                  child: _MenuButton(
                    'CHAPTERS',
                    height: h,
                    onTap: () => game.openOverlay(YeehawGame.ovChapters),
                  ),
                ),
              if (chapters && nightShift) gap,
              if (nightShift)
                Expanded(
                  child: _MenuButton(
                    'NIGHT SHIFT',
                    height: h,
                    onTap: game.startNightShiftFromMenu,
                  ),
                ),
            ],
          ),
        ],
        // Shift modifiers arrive after the first shift.
        if (data.firstShiftDone) ...[
          const SizedBox(height: 8),
          _modifierChip(),
        ],
        gap,
        Row(
          children: [
            Expanded(
              child: _MenuButton(
                'WEAPON SHOP',
                height: h,
                onTap: () => game.openOverlay(YeehawGame.ovShop),
              ),
            ),
            gap,
            Expanded(
              child: _MenuButton(
                'DAILY SPECIAL',
                height: h,
                dot: !data.dailyClaimed,
                onTap: () => game.openOverlay(YeehawGame.ovDaily),
              ),
            ),
          ],
        ),
        gap,
        Row(
          children: [
            Expanded(
              child: _MenuButton(
                'BADGES',
                height: h,
                onTap: () => game.openOverlay(YeehawGame.ovBadges),
              ),
            ),
            gap,
            Expanded(
              child: _MenuButton(
                'STATS',
                height: h,
                onTap: () => game.openOverlay(YeehawGame.ovStats),
              ),
            ),
            gap,
            Expanded(
              child: _MenuButton(
                'SETTINGS',
                height: h,
                icon: Icons.settings,
                onTap: () => game.openOverlay(YeehawGame.ovSettings),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// The player's numbers, like the menu board's prices.
  Widget _statsCard(GameData data, {required bool showTip}) {
    Widget stat(String label, String value, {Widget? icon}) => Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: YP.body(11, color: _cream.withValues(alpha: 0.75)),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[icon, const SizedBox(width: 5)],
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(value, style: YP.title(20, color: _goldLight)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      decoration: BoxDecoration(
        color: const Color(0xD91C0E06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _gold.withValues(alpha: 0.45)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              stat('HIGH SCORE COMBO', '${data.highScore}'),
              Container(
                width: 1,
                height: 34,
                color: _gold.withValues(alpha: 0.3),
              ),
              stat(
                'GREASY GOLD',
                '${data.greasyGold}',
                icon: const SizedBox(
                  width: 18,
                  height: 18,
                  child: ArtImage('icon_greasy_gold'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            "Today's iron: ${data.equipped.title}",
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: YP.body(12, color: _cream.withValues(alpha: 0.85)),
          ),
          if (showTip) ...[
            const SizedBox(height: 4),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              child: Text(
                TitleOverlay.tips[_tip],
                key: ValueKey(_tip),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: YP.body(11, color: _cream.withValues(alpha: 0.6)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Shows the active shift modifiers; tap to change them.
  Widget _modifierChip() {
    final mods = game.data.activeModifiers;
    final label = mods.isEmpty
        ? 'SHIFT MODIFIERS: NONE'
        : 'SHIFT MODIFIERS: ${mods.length} ON · x${ShiftModifier.goldFor(mods).toStringAsFixed(1)} GOLD';
    return GestureDetector(
      onTap: () => game.openOverlay(YeehawGame.ovShiftModifiers),
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: mods.isEmpty
              ? const Color(0xB31C0E06)
              : const Color(0xCC6A0E0A),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: mods.isEmpty ? _gold.withValues(alpha: 0.4) : YP.gold,
          ),
        ),
        child: Text(label, style: YP.title(12, color: YP.parchment)),
      ),
    );
  }

  /// Secrets and hat unlocks announced on the menu.
  Widget _toast(BuildContext context) => Positioned(
    left: 16,
    right: 16,
    top: MediaQuery.paddingOf(context).top + 8,
    child: ValueListenableBuilder<String?>(
      valueListenable: game.toast,
      builder: (context, message, _) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: message == null
            ? const SizedBox.shrink()
            : Container(
                key: ValueKey(message),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xF22A1A05),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: YP.gold, width: 2),
                  boxShadow: const [
                    BoxShadow(color: Color(0x88FFCC4D), blurRadius: 18),
                  ],
                ),
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  style: YP.title(15, color: YP.gold),
                ),
              ),
      ),
    ),
  );
}

TextStyle _shadowed(TextStyle s) => s.copyWith(
  shadows: const [
    Shadow(color: Color(0xCC000000), blurRadius: 6, offset: Offset(0, 1.5)),
  ],
);

/// Western lettering: a fill (gold or cream) over a thin dark outline and a
/// soft shadow. Real text, one line, never generated art.
class _Lettering extends StatelessWidget {
  const _Lettering(
    this.text, {
    required this.size,
    required this.fill,
    required this.outline,
  });

  final String text;
  final double size;
  final Gradient fill;
  final double outline;

  @override
  Widget build(BuildContext context) {
    final base = TitleOverlay._titleStyle(size);
    return Semantics(
      header: true,
      label: text,
      child: ExcludeSemantics(
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(
              text,
              maxLines: 1,
              softWrap: false,
              // A logo: sized to fit, so system text size leaves it be.
              textScaler: TextScaler.noScaling,
              style: base.copyWith(
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = outline
                  ..strokeJoin = StrokeJoin.round
                  ..color = _outline,
                shadows: [
                  Shadow(
                    color: const Color(0xAA000000),
                    blurRadius: size * 0.18,
                    offset: Offset(0, size * 0.05),
                  ),
                ],
              ),
            ),
            ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: fill.createShader,
              child: Text(
                text,
                maxLines: 1,
                softWrap: false,
                textScaler: TextScaler.noScaling,
                style: base.copyWith(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// PULL UP TO THE WINDOW: the one big gold button.
class _PrimaryButton extends StatefulWidget {
  const _PrimaryButton(this.label, {required this.onTap, this.height = 58});
  final String label;
  final double height;
  final VoidCallback onTap;

  @override
  State<_PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<_PrimaryButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduced =
        MotionPrefs.reduced || MediaQuery.of(context).disableAnimations;
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap, // the guitar sting is its sound
        child: AnimatedScale(
          scale: _pressed && !reduced ? 0.975 : 1,
          duration: const Duration(milliseconds: 90),
          child: Container(
            height: widget.height,
            width: double.infinity,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_goldLight, _gold, _goldDeep],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _outline, width: 1.5),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x99000000),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                widget.label,
                maxLines: 1,
                style: YP
                    .title(21, color: _outline)
                    .copyWith(letterSpacing: 0.6),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Every other door on the menu: one quiet, consistent button.
class _MenuButton extends StatefulWidget {
  const _MenuButton(
    this.label, {
    required this.onTap,
    this.height = 48,
    this.icon,
    this.dot = false,
  });
  final String label;
  final VoidCallback onTap;
  final double height;
  final IconData? icon;

  /// A gold dot: something new waits behind it.
  final bool dot;

  @override
  State<_MenuButton> createState() => _MenuButtonState();
}

class _MenuButtonState extends State<_MenuButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          SoundManager.instance.play(Sfx.uiTap);
          widget.onTap();
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              height: widget.height,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: _pressed
                    ? const Color(0xF23A1F0C)
                    : const Color(0xE6241208),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _gold.withValues(alpha: 0.6)),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.label,
                      maxLines: 1,
                      style: YP.title(15, color: _cream),
                    ),
                    if (widget.icon != null) ...[
                      const SizedBox(width: 6),
                      Icon(widget.icon, size: 16, color: _cream),
                    ],
                  ],
                ),
              ),
            ),
            if (widget.dot)
              Positioned(
                right: -3,
                top: -3,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: YP.gold,
                    shape: BoxShape.circle,
                    border: Border.all(color: _outline, width: 2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../game/motion.dart';
import '../game/sprite_loader.dart';
import '../game/yeehaw_game.dart';

/// The title painting, across the whole window, under the playfield.
///
/// The opening fades it in and reveals Patty's portrait; the menu sits on
/// it; PULL UP TO THE WINDOW pushes in on the drive-thru while Wave 1 fades
/// in on top. During play it only shows beside a narrow playfield (a
/// desktop browser, a landscape tablet), blurred and dark, so nobody in it
/// is ever seen twice. The painting is never stretched: see [KeyArt.place].
class KeyArtStage extends StatefulWidget {
  const KeyArtStage({
    super.key,
    required this.game,
    required this.playfieldWidth,
  });

  final YeehawGame game;

  /// The playfield's width: wider windows show the painting beside it.
  final double playfieldWidth;

  @override
  State<KeyArtStage> createState() => _KeyArtStageState();
}

class _KeyArtStageState extends State<KeyArtStage>
    with TickerProviderStateMixin {
  /// The push-in on the drive-thru.
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  /// Back from a shift: the menu fades up from black.
  late final AnimationController _back = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
    value: 1,
  );

  /// The menu's slow, small life: dust on the road, the sun's glow, a glint
  /// on the portrait's ring. A long loop (seconds since it started).
  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 90),
  );

  late KeyArtMode _mode = widget.game.keyArt.value;

  YeehawGame get game => widget.game;

  bool get _reduced => MotionPrefs.reduced || _systemReduced;
  bool _systemReduced = false;

  @override
  void initState() {
    super.initState();
    game.keyArt.addListener(_onMode);
    _syncAmbient();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _systemReduced = MediaQuery.of(context).disableAnimations;
    _syncAmbient();
  }

  @override
  void dispose() {
    game.keyArt.removeListener(_onMode);
    _enter.dispose();
    _back.dispose();
    _ambient.dispose();
    super.dispose();
  }

  void _onMode() {
    final next = game.keyArt.value;
    if (next == _mode) {
      setState(() {}); // the art may have just finished loading
      return;
    }
    final prev = _mode;
    setState(() => _mode = next);
    switch (next) {
      case KeyArtMode.enter:
        _enter.forward(from: 0);
      case KeyArtMode.menu:
        if (prev == KeyArtMode.backdrop) _back.forward(from: 0);
      case KeyArtMode.reveal:
      case KeyArtMode.backdrop:
        break;
    }
    _syncAmbient();
  }

  void _syncAmbient() {
    final live =
        !_reduced && (_mode == KeyArtMode.menu || _mode == KeyArtMode.reveal);
    if (live && !_ambient.isAnimating) {
      _ambient.repeat();
    } else if (!live && _ambient.isAnimating) {
      _ambient.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final art = GameArt.instance;
    final ui.Image? image = art.hasCustom(KeyArt.name)
        ? art[KeyArt.name]
        : null;
    final view = MediaQuery.sizeOf(context);
    final letterboxed = view.width > widget.playfieldWidth + 1;
    if (image == null || (_mode == KeyArtMode.backdrop && !letterboxed)) {
      // Nothing beside the playfield to show (a phone, mid-shift).
      return const ColoredBox(color: Colors.black);
    }
    final topInset = MediaQuery.paddingOf(context).top;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      // Beside the playfield, a tap skips the opening too.
      onTap: _mode == KeyArtMode.reveal ? game.finishReveal : null,
      child: AnimatedBuilder(
        animation: Listenable.merge([
          game.revealClock,
          _enter,
          _back,
          _ambient,
        ]),
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: KeyArtPainter(
            image: image,
            mode: _mode,
            revealT: game.revealClock.value,
            enterT: _enter.value,
            backT: _back.value,
            ambientT: _ambient.value * 90,
            topInset: _mode == KeyArtMode.backdrop ? 0 : topInset,
            reduced: _reduced,
            reducedFlashing: game.data.reducedFlashing,
          ),
        ),
      ),
    );
  }
}

/// Paints the painting for one moment of the opening, the menu, the push-in
/// or the backdrop. Public for the preview tool and tests.
class KeyArtPainter extends CustomPainter {
  KeyArtPainter({
    required this.image,
    required this.mode,
    this.revealT = 0,
    this.enterT = 0,
    this.backT = 1,
    this.ambientT = 0,
    this.topInset = 0,
    this.reduced = false,
    this.reducedFlashing = false,
  });

  final ui.Image image;
  final KeyArtMode mode;
  final double revealT, enterT, backT, ambientT, topInset;
  final bool reduced, reducedFlashing;

  KeyArtTimeline get _tl => KeyArtTimeline.of(reduced: reduced);

  /// Where the camera is looking, and how close.
  (Offset, double) get camera {
    switch (mode) {
      case KeyArtMode.reveal:
        final c = _tl.camera(revealT);
        return (
          Offset.lerp(KeyArt.opening, KeyArt.rest, c)!,
          ui.lerpDouble(1.06, 1, c)!,
        );
      case KeyArtMode.enter:
        final e = reduced ? 0.0 : Curves.easeInCubic.transform(enterT);
        return (Offset.lerp(KeyArt.rest, KeyArt.driveThru, e)!, 1 + 0.5 * e);
      case KeyArtMode.menu:
      case KeyArtMode.backdrop:
        return (KeyArt.rest, 1.0);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final full = Offset.zero & size;
    // Under a notch: the painting's own dusk colour.
    canvas.drawRect(full, Paint()..color = KeyArt.topEdge);
    final src = Offset.zero & KeyArt.art;

    if (mode == KeyArtMode.backdrop) {
      final cover = math.max(
        size.width / KeyArt.art.width,
        size.height / KeyArt.art.height,
      );
      canvas.drawImageRect(
        image,
        src,
        Rect.fromCenter(
          center: size.center(Offset.zero),
          width: KeyArt.art.width * cover,
          height: KeyArt.art.height * cover,
        ),
        Paint()
          ..filterQuality = FilterQuality.low
          ..imageFilter = ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
      );
      canvas.drawRect(full, Paint()..color = const Color(0xB8000000));
      return;
    }

    final (focus, zoom) = camera;
    final p = KeyArt.place(size, focus: focus, zoom: zoom, topInset: topInset);
    if (!p.coversWidth(size)) {
      // An ultrawide window: the painting whole in the middle, its own
      // colours softly filling the sides.
      final cover = math.max(
        size.width / KeyArt.art.width,
        size.height / KeyArt.art.height,
      );
      canvas.drawImageRect(
        image,
        src,
        Rect.fromCenter(
          center: size.center(Offset.zero),
          width: KeyArt.art.width * cover,
          height: KeyArt.art.height * cover,
        ),
        Paint()
          ..filterQuality = FilterQuality.low
          ..imageFilter = ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
      );
      canvas.drawRect(full, Paint()..color = const Color(0x8C000000));
    }
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, topInset, size.width, size.height));
    canvas.drawImageRect(
      image,
      src,
      p.dest,
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();

    if (!reduced && mode != KeyArtMode.enter) _ambient(canvas, size, p);
    _menuShade(canvas, size);

    if (mode == KeyArtMode.reveal) {
      final t = revealT;
      final ring = p.medallion;
      // Dusk over the portrait, lifting.
      final dusk = 1 - _tl.dusk(t);
      if (dusk > 0.001) {
        final r = ring.width / 2 * 1.9;
        canvas.drawCircle(
          ring.center,
          r,
          Paint()
            ..shader = ui.Gradient.radial(
              ring.center,
              r,
              [
                Color.fromRGBO(30, 11, 6, 0.97 * dusk),
                Color.fromRGBO(30, 11, 6, 0.9 * dusk),
                const Color(0x001E0B06),
              ],
              const [0, 0.55, 1],
            ),
        );
        // ...and over the whole sky a little, so the portrait is the last
        // thing to light up.
        canvas.drawRect(
          full,
          Paint()
            ..shader = ui.Gradient.linear(
              Offset.zero,
              Offset(0, size.height * 0.6),
              [Color.fromRGBO(12, 4, 2, 0.6 * dusk), const Color(0x000C0402)],
            ),
        );
      }
      // A warm halo as the portrait arrives (slow: never a flash).
      final glow = _tl.portrait(t);
      if (!reducedFlashing && glow > 0 && glow < 1) {
        canvas.drawCircle(
          ring.center,
          ring.width / 2 * 1.02,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = ring.width * 0.05
            ..color = Color.fromRGBO(
              255,
              205,
              110,
              0.32 * math.sin(glow * math.pi),
            )
            ..maskFilter = ui.MaskFilter.blur(
              BlurStyle.normal,
              ring.width * 0.04,
            ),
        );
      }
      // From black.
      final black = 1 - _tl.desert(t);
      if (black > 0.001) {
        canvas.drawRect(full, Paint()..color = Color.fromRGBO(0, 0, 0, black));
      }
    }

    if (mode == KeyArtMode.menu && backT < 1) {
      canvas.drawRect(
        full,
        Paint()..color = Color.fromRGBO(0, 0, 0, 1 - backT),
      );
    }
  }

  /// A soft shade across the window behind the menu's words and buttons,
  /// so they read on the brightest sky without hiding the painting.
  void _menuShade(Canvas canvas, Size size) {
    double words, buttons;
    switch (mode) {
      case KeyArtMode.reveal:
        words = _tl.title(revealT);
        buttons = _tl.controls(revealT);
      case KeyArtMode.menu:
        words = buttons = 1;
      case KeyArtMode.enter:
        words = buttons = (1 - enterT * 3).clamp(0.0, 1.0);
      case KeyArtMode.backdrop:
        return;
    }
    if (words <= 0 && buttons <= 0) return;
    final top = KeyArt.place(size, topInset: topInset).medallion.bottom;
    canvas.drawRect(
      Rect.fromLTRB(0, top - 60, size.width, top + 520),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, top - 60),
          Offset(0, top + 520),
          [
            const Color(0x00140803),
            Color.fromRGBO(20, 8, 3, 0.38 * words),
            Color.fromRGBO(20, 8, 3, 0.30 * buttons),
            const Color(0x00140803),
          ],
          const [0, 60 / 580, 360 / 580, 1],
        ),
    );
  }

  /// Dust drifting along the road, the sun breathing, and now and then the
  /// light running across the portrait's gold ring.
  void _ambient(Canvas canvas, Size size, ArtPlacement p) {
    final t = ambientT;
    final s = p.scale;
    // The sun's glow, swelling and settling over seven seconds.
    final sun = p.map(KeyArt.sun);
    final sunR = 340 * s;
    canvas.drawCircle(
      sun,
      sunR,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(sun, sunR, [
          Color.fromRGBO(
            255,
            176,
            80,
            0.10 + 0.05 * math.sin(t * 2 * math.pi / 7),
          ),
          const Color(0x00FFB050),
        ]),
    );
    // Dust on the road: a few motes, drifting left on the breeze.
    final dust = Paint()..color = const Color(0x66F7D9A8);
    for (var i = 0; i < 22; i++) {
      final seed = (i * 7919) % 1000 / 1000.0;
      final speed = 18 + 40 * ((i * 104729) % 1000 / 1000.0);
      final x0 = seed * KeyArt.art.width;
      final x = (x0 - speed * t) % KeyArt.art.width; // native px, wrapping
      final y =
          KeyArt.horizon +
          40 +
          (KeyArt.art.height - KeyArt.horizon - 80) *
              ((i * 15485863) % 1000 / 1000.0) +
          math.sin(t * 0.8 + i) * 12;
      final at = p.map(Offset(x, y));
      if (at.dx < -4 || at.dx > size.width + 4) continue;
      canvas.drawCircle(at, 0.9 + 1.4 * seed, dust);
    }
    // Every nine seconds, light runs across the gold ring (1.4 s).
    final phase = t % 9;
    if (phase < 1.4) {
      final ring = p.medallion;
      final k = phase / 1.4;
      final x = ring.left - ring.width * 0.4 + ring.width * 1.8 * k;
      canvas.save();
      canvas.clipPath(Path()..addOval(ring));
      canvas.drawRect(
        ring,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.linear(
            Offset(x - ring.width * 0.18, ring.top),
            Offset(x + ring.width * 0.18, ring.bottom),
            const [Color(0x00FFE6A8), Color(0x2EFFE6A8), Color(0x00FFE6A8)],
            const [0, 0.5, 1],
          ),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(KeyArtPainter old) =>
      old.image != image ||
      old.mode != mode ||
      old.revealT != revealT ||
      old.enterT != enterT ||
      old.backT != backT ||
      old.ambientT != ambientT ||
      old.topInset != topInset ||
      old.reduced != reduced ||
      old.reducedFlashing != reducedFlashing;
}

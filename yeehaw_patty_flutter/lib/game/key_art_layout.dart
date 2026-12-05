/// The title painting (assets/images/key_art.webp): where it sits on any
/// screen, and the timing of the opening that reveals it.
///
/// The painting is landscape; the game is portrait. It is never stretched:
/// it covers the screen at its own proportions and is cropped around a
/// focus point, so Patty's portrait and Patty herself stay in view on a
/// phone, a tablet or a desktop browser. Pure math, unit-tested.
library;

import 'dart:math' as math;
import 'dart:ui';

/// What the painting is doing behind the game.
enum KeyArtMode {
  /// The opening: the desert fades in, the camera settles, the portrait and
  /// the title appear.
  reveal,

  /// The main menu, over the painting.
  menu,

  /// PULL UP TO THE WINDOW: the camera pushes in on the drive-thru while
  /// the first wave fades in over it.
  enter,

  /// Gameplay (and every other screen): the painting rests, blurred and
  /// dark, only where a wide window shows beside the playfield.
  backdrop,
}

class KeyArt {
  KeyArt._();

  static const name = 'key_art';

  /// The painting's own size, in pixels. Every point below is in these.
  static const Size art = Size(2720, 1536);

  /// Patty's portrait: the gold ring's centre and outer radius.
  static const Offset medallion = Offset(1357, 263);
  static const double medallionRadius = 222;

  /// Alvie in his rocking chair, bottom-left.
  static const Rect alvie = Rect.fromLTRB(760, 1345, 935, 1536);

  /// Patty and the fair's sign beneath her.
  static const Rect patty = Rect.fromLTRB(1200, 1165, 1545, 1515);

  /// The drive-thru's window, where the first wave starts.
  static const Offset driveThru = Offset(1850, 1080);

  /// The setting sun.
  static const Offset sun = Offset(1045, 1065);

  /// The horizon line, and the ground in front of it.
  static const double horizon = 1060;

  /// Where the menu keeps its eye: the portrait above Patty.
  static const Offset rest = Offset(1365, 780);

  /// Where the opening starts: Alvie, the shot-up sign and the tumbleweed.
  static const Offset opening = Offset(880, 900);

  /// The colour of the painting's top edge, for the strip under a notch.
  static const Color topEdge = Color(0xFF3C1D12);

  /// The painting in a [view], never distorted: it fills the height and
  /// is cropped at the sides around [focus] (clamped so no edge shows),
  /// magnified by [zoom] (1 or more). A window wider than the painting
  /// (an ultrawide monitor) shows all of it, centred, rather than crop
  /// away the portrait or Patty: see [ArtPlacement.coversWidth]. A
  /// [topInset] (a notch, a status bar) is left to the painting's
  /// top-edge colour so the portrait is never under it.
  static ArtPlacement place(
    Size view, {
    Offset focus = rest,
    double zoom = 1,
    double topInset = 0,
  }) {
    final h = math.max(1.0, view.height - topInset);
    final s = h / art.height * math.max(1.0, zoom);
    final w = art.width * s, ah = art.height * s;
    final left = w >= view.width
        ? (view.width / 2 - focus.dx * s).clamp(view.width - w, 0.0)
        : (view.width - w) / 2;
    final top = (topInset + h / 2 - focus.dy * s).clamp(
      view.height - ah,
      topInset,
    );
    return ArtPlacement(Offset(left, top), s);
  }
}

/// Where the painting landed: its top-left corner and its scale.
class ArtPlacement {
  const ArtPlacement(this.origin, this.scale);
  final Offset origin;
  final double scale;

  /// A point of the painting, on screen.
  Offset map(Offset p) => origin + p * scale;

  /// A part of the painting, on screen.
  Rect mapRect(Rect r) => Rect.fromPoints(map(r.topLeft), map(r.bottomRight));

  /// The whole painting, on screen.
  Rect get dest => origin & (KeyArt.art * scale);

  /// Whether it fills the width (only an ultrawide window shows margins,
  /// which the painting fills with a blurred copy of itself).
  bool coversWidth(Size view) =>
      dest.left <= 0.5 && dest.right >= view.width - 0.5;

  /// Patty's portrait ring, on screen.
  Rect get medallion => Rect.fromCircle(
    center: map(KeyArt.medallion),
    radius: KeyArt.medallionRadius * scale,
  );
}

/// The opening, second by second. Between 3 and 5 seconds; shorter with
/// Reduced Motion, which keeps only the fades. Shared by the painting and
/// the menu that writes the title over it, so the two never drift.
class KeyArtTimeline {
  const KeyArtTimeline._(this.reduced);

  static const normal = KeyArtTimeline._(false);
  static const calm = KeyArtTimeline._(true);
  static KeyArtTimeline of({required bool reduced}) => reduced ? calm : normal;

  final bool reduced;

  /// Seconds, start to finish (the menu is live at the end).
  double get length => reduced ? 2.4 : 3.6;

  /// The desert fading in from black.
  double desert(double t) => _ease(t, 0, reduced ? 0.6 : 1.0);

  /// The camera drifting from Alvie's side of the road to the portrait.
  double camera(double t) => reduced ? 1 : _curve(t, 0, 2.4);

  /// The dusk that hides the portrait lifting.
  double dusk(double t) => _ease(t, reduced ? 0.3 : 0.8, reduced ? 0.9 : 1.8);

  /// The portrait settling into its ring.
  double portrait(double t) =>
      _ease(t, reduced ? 0.4 : 1.0, reduced ? 1.0 : 1.9);

  /// The words, one line after another.
  double title(double t) => _ease(t, reduced ? 1.0 : 2.2, reduced ? 1.5 : 2.8);
  double subtitle(double t) =>
      _ease(t, reduced ? 1.2 : 2.45, reduced ? 1.7 : 3.0);
  double tagline(double t) =>
      _ease(t, reduced ? 1.4 : 2.7, reduced ? 1.9 : 3.2);

  /// The menu's buttons.
  double controls(double t) =>
      _ease(t, reduced ? 1.8 : 3.0, reduced ? 2.4 : 3.6);

  static double _phase(double t, double a, double b) =>
      ((t - a) / (b - a)).clamp(0.0, 1.0);

  static double _ease(double t, double a, double b) {
    final x = _phase(t, a, b);
    return 1 - math.pow(1 - x, 3).toDouble(); // ease-out cubic
  }

  static double _curve(double t, double a, double b) {
    final x = _phase(t, a, b);
    return x < 0.5
        ? 4 * x * x * x
        : 1 - math.pow(-2 * x + 2, 3).toDouble() / 2; // ease-in-out cubic
  }
}

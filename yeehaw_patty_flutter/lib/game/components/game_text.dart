import 'package:flutter/painting.dart';

enum TextAnchor { center, topLeft, topRight }

/// Draws drop-shadowed text straight onto the game canvas.
class GameText {
  GameText._();

  static const western = 'Rye';
  static const deadpan = 'SpecialElite';
  static const receipt = 'CourierPrime';

  static const _cacheLimit = 128;

  /// Release native paragraph resources between runs or on memory pressure.
  static void clearCache() {
    for (final painter in _cache.values) {
      painter.dispose();
    }
    _cache.clear();
  }

  static final _cache =
      <
        (String, double, Color, String, TextAnchor, double, bool),
        TextPainter
      >{};

  static Size draw(
    Canvas canvas,
    String text,
    Offset position, {
    double size = 20,
    Color color = const Color(0xFFFFFFFF),
    String font = western,
    TextAnchor anchor = TextAnchor.center,
    double maxWidth = 360,
    double opacity = 1,
    bool shadow = true,
  }) {
    if (opacity <= 0.01 || text.isEmpty) return Size.zero;
    final key = (text, size, color, font, anchor, maxWidth, shadow);
    final cacheable = opacity == 1;
    TextPainter? cached = cacheable ? _cache.remove(key) : null;
    if (cached != null) _cache[key] = cached;
    final painter =
        cached ??
        _layout(text, size, color, font, anchor, maxWidth, opacity, shadow);
    if (cacheable && cached == null) {
      if (_cache.length >= _cacheLimit) {
        _cache.remove(_cache.keys.first)?.dispose();
      }
      _cache[key] = painter;
    }
    final Offset origin = switch (anchor) {
      TextAnchor.center =>
        position - Offset(painter.width / 2, painter.height / 2),
      TextAnchor.topLeft => position,
      TextAnchor.topRight => position - Offset(painter.width, 0),
    };
    painter.paint(canvas, origin);
    final result = Size(painter.width, painter.height);
    if (!cacheable) painter.dispose();
    return result;
  }

  /// The width [text] takes on one line (for keeping it on screen).
  static double measure(
    String text, {
    double size = 20,
    String font = western,
    double maxWidth = 360,
  }) {
    if (text.isEmpty) return 0;
    final p = _layout(
      text,
      size,
      const Color(0xFFFFFFFF),
      font,
      TextAnchor.center,
      maxWidth,
      1,
      true,
    );
    final w = p.width;
    p.dispose();
    return w;
  }

  static TextPainter _layout(
    String text,
    double size,
    Color color,
    String font,
    TextAnchor anchor,
    double maxWidth,
    double opacity,
    bool shadow,
  ) {
    final style = TextStyle(
      fontFamily: font,
      fontSize: size,
      color: color.withValues(alpha: color.a * opacity),
      height: 1.15,
      shadows: shadow
          ? [
              Shadow(
                color: Color.fromRGBO(0, 0, 0, 0.8 * opacity),
                offset: const Offset(2, 2),
                blurRadius: 0,
              ),
            ]
          : null,
    );
    return TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: anchor == TextAnchor.center
          ? TextAlign.center
          : (anchor == TextAnchor.topLeft ? TextAlign.left : TextAlign.right),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
  }
}

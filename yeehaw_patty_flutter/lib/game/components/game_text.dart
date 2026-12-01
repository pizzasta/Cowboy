import 'package:flutter/painting.dart';

enum TextAnchor { center, topLeft, topRight }

/// Draws drop-shadowed text straight onto the game canvas.
class GameText {
  GameText._();

  static const western = 'Rye';
  static const deadpan = 'SpecialElite';
  static const receipt = 'CourierPrime';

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
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: anchor == TextAnchor.center
          ? TextAlign.center
          : (anchor == TextAnchor.topLeft ? TextAlign.left : TextAlign.right),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
    final Offset origin = switch (anchor) {
      TextAnchor.center =>
        position - Offset(painter.width / 2, painter.height / 2),
      TextAnchor.topLeft => position,
      TextAnchor.topRight => position - Offset(painter.width, 0),
    };
    painter.paint(canvas, origin);
    return Size(painter.width, painter.height);
  }
}

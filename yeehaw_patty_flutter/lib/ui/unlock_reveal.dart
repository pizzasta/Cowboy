import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../game/game_data.dart';
import '../game/motion.dart';
import 'theme.dart';

/// The moment a new weapon is yours: it swings in over slowly turning rays,
/// with its name and what it does. Calm under Reduced Motion (no spin, no
/// bounce) and never flashes.
class WeaponReveal extends StatefulWidget {
  const WeaponReveal({super.key, required this.weapon, required this.onClose});
  final Weapon weapon;
  final VoidCallback onClose;

  @override
  State<WeaponReveal> createState() => _WeaponRevealState();
}

class _WeaponRevealState extends State<WeaponReveal>
    with TickerProviderStateMixin {
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final AnimationController _rays = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );

  bool get _still =>
      MotionPrefs.reduced || MediaQuery.of(context).disableAnimations;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_still) {
      _in.value = 1;
    } else {
      if (!_in.isAnimating && _in.value == 0) _in.forward();
      if (!_rays.isAnimating) _rays.repeat();
    }
  }

  @override
  void dispose() {
    _in.dispose();
    _rays.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.weapon;
    return Material(
      type: MaterialType.transparency,
      child: Container(
        color: Colors.black.withValues(alpha: 0.82),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: AnimatedBuilder(
          animation: Listenable.merge([_in, _rays]),
          builder: (context, _) {
            final t = _in.value;
            final pop = Curves.elasticOut.transform(t.clamp(0.0, 1.0));
            final fade = Curves.easeOut.transform(
              ((t - 0.35) / 0.65).clamp(0.0, 1.0),
            );
            final art = MediaQuery.sizeOf(context).height < 700 ? 150.0 : 220.0;
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Opacity(
                      opacity: Curves.easeOut.transform(
                        (t / 0.3).clamp(0.0, 1.0),
                      ),
                      child: Text(
                        'NEW IRON UNLOCKED',
                        textAlign: TextAlign.center,
                        style: YP.title(26, color: YP.gold),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: art,
                      height: art,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _Rays(
                                turn: _rays.value,
                                strength: Curves.easeOut.transform(t),
                              ),
                            ),
                          ),
                          Transform.rotate(
                            angle: _still ? 0 : (1 - pop) * -0.6,
                            child: Transform.scale(
                              scale: 0.4 + 0.6 * pop,
                              child: SizedBox(
                                width: art * 0.68,
                                height: art * 0.68,
                                child: w.iconAsset != null
                                    ? ArtImage(w.iconAsset!)
                                    : Center(
                                        child: Text(
                                          w.emoji,
                                          style: const TextStyle(fontSize: 90),
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Opacity(
                      opacity: fade,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            w.title.toUpperCase(),
                            textAlign: TextAlign.center,
                            style: YP.title(22),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            w.tagline,
                            textAlign: TextAlign.center,
                            style: YP.body(14),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Equipped and ready.',
                            style: YP.body(13, color: YP.gold),
                          ),
                          const SizedBox(height: 12),
                          WoodButton("LOCK 'N' LOAD", onTap: widget.onClose),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Soft golden rays, turning slowly.
class _Rays extends CustomPainter {
  _Rays({required this.turn, required this.strength});
  final double turn, strength;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(
      c,
      r * 0.75,
      Paint()
        ..shader = RadialGradient(
          colors: [
            YP.gold.withValues(alpha: 0.45 * strength),
            YP.gold.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r * 0.75)),
    );
    const n = 12;
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFFE6A0).withValues(alpha: 0.35 * strength),
          const Color(0xFFFFE6A0).withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    for (var i = 0; i < n; i++) {
      final a = turn * 2 * math.pi + i * 2 * math.pi / n;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + r * math.cos(a - 0.09), c.dy + r * math.sin(a - 0.09))
        ..lineTo(c.dx + r * math.cos(a + 0.09), c.dy + r * math.sin(a + 0.09))
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_Rays old) => old.turn != turn || old.strength != strength;
}

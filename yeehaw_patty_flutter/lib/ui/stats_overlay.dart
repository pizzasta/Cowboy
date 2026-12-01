import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../game/game_data.dart';
import '../game/yeehaw_game.dart';
import 'theme.dart';

/// The crooked, greasy "Employee of the Month" corkboard of absurd lifetime stats.
class StatsOverlay extends StatelessWidget {
  const StatsOverlay({super.key, required this.game});
  final YeehawGame game;

  @override
  Widget build(BuildContext context) {
    final data = game.data;
    String n(int v) => v.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    final rows = [
      for (final s in Stat.values) (s.label.toUpperCase(), n(data.stat(s))),
      ('HIGHEST WAVE', n(data.highestWave)),
      ('HIGH SCORE', n(data.highScore)),
    ];
    return OverlayScaffold(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Transform.rotate(
            angle: -0.025, // hung crooked, obviously
            child: Container(
              width: 340,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: YP.wood,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: YP.woodDark, width: 6),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black87,
                    blurRadius: 20,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: CustomPaint(
                painter: _CorkPainter(),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
                  child: Column(
                    children: [
                      // Ribbon banner
                      Transform.rotate(
                        angle: 0.02,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [YP.parchment, YP.parchmentDark],
                            ),
                            border: Border.all(color: YP.woodDark, width: 2),
                          ),
                          child: Text(
                            'EMPLOYEE OF THE MONTH',
                            style: YP
                                .title(19, color: YP.ink)
                                .copyWith(shadows: []),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Polaroid
                      Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.topCenter,
                        children: [
                          Transform.rotate(
                            angle: 0.05,
                            child: Container(
                              decoration: const BoxDecoration(
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black54,
                                    blurRadius: 8,
                                    offset: Offset(2, 4),
                                  ),
                                ],
                              ),
                              child: const ArtImage(
                                'alvie_polaroid',
                                width: 150,
                              ),
                            ),
                          ),
                          const Positioned(
                            top: -6,
                            child: _Pin(color: Color(0xFFD9261A)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Pinned stat sheet
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Transform.rotate(
                            angle: -0.015,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                12,
                                14,
                                14,
                              ),
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Color(0xFFF4E8CC),
                                    Color(0xFFE3D2AA),
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black45,
                                    blurRadius: 6,
                                    offset: Offset(1, 3),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Center(
                                    child: Text(
                                      'LIFETIME STATISTICS',
                                      style: YP
                                          .title(17, color: YP.ink)
                                          .copyWith(
                                            shadows: [],
                                            decoration:
                                                TextDecoration.underline,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  for (final (label, value) in rows)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 3,
                                      ),
                                      child: Row(
                                        children: [
                                          Text(
                                            '★ ',
                                            style: YP.body(14, color: YP.ink),
                                          ),
                                          Expanded(
                                            child: Text(
                                              '$label:',
                                              style: YP.body(13, color: YP.ink),
                                            ),
                                          ),
                                          Text(
                                            value,
                                            style: YP
                                                .title(15, color: YP.ink)
                                                .copyWith(shadows: []),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const Positioned(
                            top: -6,
                            left: 8,
                            child: _Pin(color: Color(0xFF2A6FD9)),
                          ),
                          // Grease stamp
                          Positioned(
                            right: 4,
                            bottom: -4,
                            child: Transform.rotate(
                              angle: -0.3,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: const Color(0x995A6A9A),
                                    width: 2.5,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  'GREASE',
                                  style: YP
                                      .title(14, color: const Color(0x995A6A9A))
                                      .copyWith(shadows: []),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
          WoodButton(
            'CLOSE',
            onTap: () => game.closeOverlay(YeehawGame.ovStats),
          ),
        ],
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [Colors.white70, color],
          center: const Alignment(-0.4, -0.4),
        ),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 3, offset: Offset(1, 2)),
        ],
      ),
    );
  }
}

/// Speckled cork texture.
class _CorkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFB98A56),
    );
    final rng = math.Random(7);
    final dark = Paint()..color = const Color(0x55603A1A);
    final light = Paint()..color = const Color(0x40F2D2A0);
    for (var i = 0; i < 900; i++) {
      final p = Offset(
        rng.nextDouble() * size.width,
        rng.nextDouble() * size.height,
      );
      canvas.drawCircle(
        p,
        rng.nextDouble() * 2.2 + 0.4,
        rng.nextBool() ? dark : light,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// The drive-thru intercom: a crackling speaker banner that slides in at the
/// top for each story wave. Purely decorative — it never blocks taps.
class IntercomBanner extends StatefulWidget {
  const IntercomBanner({
    super.key,
    required this.line,
    this.reducedFlashing,
    this.onBottom,
  });

  final ValueNotifier<String?> line;

  /// Where the panel's bottom edge rests while a line is up (null when it
  /// is hidden), so the game keeps targets out from behind it. Its height
  /// follows the system text size, so it's measured, not assumed.
  final ValueChanged<double?>? onBottom;

  /// When true, no crackle jitter or flicker (Settings > Reduced Flashing).
  final ValueGetter<bool>? reducedFlashing;

  @override
  State<IntercomBanner> createState() => _IntercomBannerState();
}

class _IntercomBannerState extends State<IntercomBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _static = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  )..repeat();
  String _shown = '';
  final _panelKey = GlobalKey();

  void _report(double top, bool shown) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _panelKey.currentContext?.findRenderObject() as RenderBox?;
      widget.onBottom?.call(
        shown && box != null && box.hasSize ? top + box.size.height : null,
      );
    });
  }

  @override
  void dispose() {
    _static.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: widget.line,
      builder: (context, text, _) {
        if (text != null) _shown = text;
        final top = MediaQuery.paddingOf(context).top + 150;
        _report(top, text != null);
        return AnimatedPositioned(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutBack,
          top: text == null ? -140 : top,
          left: 16,
          right: 16,
          child: IgnorePointer(
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: text == null ? 0 : 1,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: AnimatedBuilder(
                    animation: _static,
                    builder: (context, child) {
                      if (widget.reducedFlashing?.call() ?? false) {
                        return child!;
                      }
                      // Radio crackle: a tiny jitter and flicker.
                      final r = math.Random((_static.value * 1000).floor());
                      return Transform.translate(
                        offset: Offset(
                          r.nextDouble() * 1.4 - 0.7,
                          r.nextDouble() * 1.4 - 0.7,
                        ),
                        child: Opacity(
                          opacity: 0.88 + r.nextDouble() * 0.12,
                          child: child,
                        ),
                      );
                    },
                    child: KeyedSubtree(key: _panelKey, child: _panel(_shown)),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _panel(String text) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      decoration: BoxDecoration(
        color: const Color(0xF21A1410),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: YP.woodLight, width: 2),
        boxShadow: const [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Speaker grille
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: const Color(0xFF3A3A3A),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF8A8A8A), width: 2),
            ),
            child: CustomPaint(painter: _GrillePainter()),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'INTERCOM  •  *KSSHHT*',
                  style: YP.body(10, color: YP.neonRed),
                ),
                const SizedBox(height: 2),
                Text('"$text"', style: YP.body(14, color: YP.parchment)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GrillePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFF151515)
      ..strokeWidth = 2;
    for (var i = 1; i < 5; i++) {
      final y = size.height * i / 5;
      canvas.drawLine(
        Offset(size.width * 0.22, y),
        Offset(size.width * 0.78, y),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../game/sound_manager.dart';
import '../game/motion.dart';
import '../game/sprite_loader.dart';

class YP {
  YP._();
  static const parchment = Color(0xFFF0DBAD);
  static const parchmentDark = Color(0xFFD6B885);
  static const ink = Color(0xFF331C0D);
  static const wood = Color(0xFF6B3D1F);
  static const woodLight = Color(0xFF8E5A2E);
  static const woodDark = Color(0xFF3F2210);
  static const gold = Color(0xFFFFCC4D);
  static const blood = Color(0xFFA61410);
  static const neonRed = Color(0xFFFF2A1A);

  static const western = 'Rye';
  static const deadpan = 'SpecialElite';
  static const receipt = 'CourierPrime';

  static TextStyle title(double size, {Color color = parchment}) => TextStyle(
    fontFamily: western,
    fontSize: size,
    color: color,
    height: 1.1,
    shadows: const [Shadow(color: Colors.black, offset: Offset(2, 2))],
  );

  static TextStyle body(double size, {Color color = parchment}) => TextStyle(
    fontFamily: deadpan,
    fontSize: size,
    color: color,
    height: 1.25,
  );
}

/// Shows a game image (your PNG, or its drawn placeholder) in Flutter UI.
class ArtImage extends StatelessWidget {
  const ArtImage(
    this.name, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.opacity = 1,
  });
  final String name;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return RawImage(
      image: GameArt.instance[name],
      width: width,
      height: height,
      fit: fit,
      opacity: AlwaysStoppedAnimation(opacity),
      filterQuality: FilterQuality.medium,
    );
  }
}

/// A weathered wooden plank button.
class WoodButton extends StatefulWidget {
  const WoodButton(
    this.label, {
    super.key,
    required this.onTap,
    this.width = 230,
    this.fontSize = 18,
    this.icon,
  });
  final String label;
  final VoidCallback onTap;
  final double width;
  final double fontSize;
  final IconData? icon;

  @override
  State<WoodButton> createState() => _WoodButtonState();
}

class _WoodButtonState extends State<WoodButton> {
  bool _pressed = false;
  @override
  Widget build(BuildContext context) {
    final reduced =
        MediaQuery.of(context).disableAnimations || MotionPrefs.reduced;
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
        child: AnimatedContainer(
          duration: reduced
              ? Duration.zero
              : Duration(milliseconds: _pressed ? 65 : 125),
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(
            0,
            _pressed && !reduced ? 2 : 0,
            0,
          ),
          width: widget.width,
          padding: const EdgeInsets.symmetric(
            vertical: 13,
            horizontal: 14,
          ), // ~44pt tap target
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [YP.woodLight, YP.wood, YP.woodDark],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: YP.woodDark, width: 3),
            boxShadow: [
              BoxShadow(
                color: Colors.black54,
                offset: Offset(0, _pressed ? 2 : 4),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  style: YP.title(widget.fontSize),
                ),
              ),
              if (widget.icon != null) ...[
                const SizedBox(width: 8),
                Icon(
                  widget.icon,
                  color: YP.parchment,
                  size: widget.fontSize + 2,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The glowing, flickering red neon call-to-action.
class NeonButton extends StatefulWidget {
  const NeonButton(
    this.label, {
    super.key,
    required this.onTap,
    this.width = 290,
    this.fontSize = 24,
  });
  final String label;
  final VoidCallback onTap;
  final double width;
  final double fontSize;

  @override
  State<NeonButton> createState() => _NeonButtonState();
}

class _NeonButtonState extends State<NeonButton>
    with SingleTickerProviderStateMixin {
  bool _pressed = false;
  late final AnimationController _flicker = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat();

  @override
  void dispose() {
    _flicker.dispose();
    super.dispose();
  }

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
          SoundManager.instance.play(Sfx.revolver, volume: 0.5);
          widget.onTap();
        },
        child: AnimatedSlide(
          offset:
              _pressed &&
                  !MotionPrefs.reduced &&
                  !MediaQuery.of(context).disableAnimations
              ? const Offset(0, 0.035)
              : Offset.zero,
          duration:
              MotionPrefs.reduced || MediaQuery.of(context).disableAnimations
              ? Duration.zero
              : Duration(milliseconds: _pressed ? 65 : 125),
          curve: Curves.easeOutCubic,
          child: AnimatedBuilder(
            animation: _flicker,
            builder: (context, child) {
              final t = _flicker.value * 2 * math.pi;
              // Mostly steady glow with the occasional dying-neon stutter.
              // (Rare enough to stay well under 3 flickers a second.)
              final stutter = (math.sin(t * 3) > 0.97 || (t > 4.0 && t < 4.15))
                  ? 0.35
                  : 1.0;
              final glow = (0.75 + 0.25 * math.sin(t * 2)) * stutter;
              return Container(
                width: widget.width,
                padding: const EdgeInsets.symmetric(
                  vertical: 16,
                  horizontal: 16,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFE0281C), Color(0xFF9A0F0A)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Color.lerp(
                      const Color(0xFF5A0805),
                      const Color(0xFFFF8A70),
                      glow,
                    )!,
                    width: 3,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: YP.neonRed.withValues(alpha: 0.75 * glow),
                      blurRadius: 24 * glow,
                      spreadRadius: 2,
                    ),
                    const BoxShadow(
                      color: Colors.black54,
                      offset: Offset(0, 5),
                    ),
                  ],
                ),
                child: child,
              );
            },
            // A long label ("RETRY CHAPTER 2") shrinks to one line rather
            // than wrapping and doubling the button's height.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                widget.label,
                textAlign: TextAlign.center,
                style: YP.title(widget.fontSize, color: Colors.white),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A saloon-style wooden sign panel with a header plank.
class WoodPanel extends StatelessWidget {
  const WoodPanel({
    super.key,
    required this.title,
    required this.child,
    this.maxWidth = 380,
  });
  final String title;
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 10),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [YP.woodLight, YP.woodDark],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(40),
                bottom: Radius.circular(6),
              ),
              border: Border.all(color: Colors.black87, width: 3),
            ),
            child: Center(
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: YP.title(28),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [YP.wood, YP.woodDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.black87, width: 3),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black87,
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: child,
          ),
        ],
      ),
    );
  }
}

/// Full-screen dim backdrop that centers its child and can scroll on small phones.
class OverlayScaffold extends StatelessWidget {
  const OverlayScaffold({super.key, required this.child, this.dim = 0.7});
  final Widget child;
  final double dim;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: dim),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
            child: child,
          ),
        ),
      ),
    );
  }
}

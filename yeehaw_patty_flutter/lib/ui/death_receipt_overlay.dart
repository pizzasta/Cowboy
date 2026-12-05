import 'dart:typed_data';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../game/yeehaw_game.dart';
import 'share_image.dart';
import 'theme.dart';

/// Game over: a crumpled thermal-paper receipt prints down from the top.
class DeathReceiptOverlay extends StatefulWidget {
  const DeathReceiptOverlay({super.key, required this.game});
  final YeehawGame game;

  @override
  State<DeathReceiptOverlay> createState() => _DeathReceiptOverlayState();
}

class _DeathReceiptOverlayState extends State<DeathReceiptOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _print = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward();
  final GlobalKey _paperKey = GlobalKey();
  final GlobalKey _shareKey = GlobalKey();
  bool _hideButtons = false;
  bool _sharing = false;

  /// Renders the receipt to a PNG and opens the native share sheet.
  Future<void> _share() async {
    if (_sharing) return;
    _sharing = true;
    try {
      final boundary =
          _paperKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose(); // release the GPU copy as soon as it's encoded
      if (bytes == null) return;
      final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
      final origin = box == null
          ? null
          : box.localToGlobal(Offset.zero) & box.size; // required on iPad
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes.buffer.asUint8List(),
              mimeType: 'image/png',
              name: 'yeehaw_patty_receipt.png',
            ),
          ],
          text: 'My Yeehaw Patty death receipt. TOTAL: YOU ARE COOKED.',
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      // Sharing is a bonus; never crash the game over it.
    } finally {
      _sharing = false;
    }
  }

  @override
  void dispose() {
    _print.dispose();
    super.dispose();
  }

  /// One clear choice above the receipt: RIDE AGAIN, or (past Chapter 1)
  /// RETRY CHAPTER, so losing at Wave 24 never means starting over at Wave
  /// 1. Starting over from Wave 1 is a smaller button below the receipt.
  List<Widget> _retryButtons() {
    final game = widget.game;
    final chapter = game.lastChapter;
    if (game.lastRunNight) {
      return [
        NeonButton(
          'NIGHT SHIFT AGAIN',
          onTap: game.startNightShift,
          width: 260,
        ),
        const SizedBox(height: 12),
      ];
    }
    if (chapter == null || chapter.number <= 1) {
      return [
        NeonButton('RIDE AGAIN', onTap: game.startRun, width: 260),
        const SizedBox(height: 12),
      ];
    }
    return [
      NeonButton(
        'RETRY CHAPTER ${chapter.number}',
        onTap: game.retryChapter,
        width: 260,
      ),
      const SizedBox(height: 4),
      Text(
        'FROM WAVE ${chapter.startWave} · ${chapter.title.toUpperCase()}',
        textAlign: TextAlign.center,
        style: YP.body(12, color: YP.gold),
      ),
      const SizedBox(height: 12),
    ];
  }

  /// Wave 1 is a second option only when the main one starts elsewhere.
  bool get _offersWaveOne {
    final game = widget.game;
    final chapter = game.lastChapter;
    return game.lastRunNight || (chapter != null && chapter.number > 1);
  }

  @override
  Widget build(BuildContext context) {
    final run = widget.game.lastRun;
    if (run == null) return const SizedBox.shrink();
    return Material(
      color: Colors.black.withValues(alpha: 0.65),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _hideButtons ? () => setState(() => _hideButtons = false) : null,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 30),
            child: Column(
              children: [
                if (!_hideButtons) ..._retryButtons(),
                // Printer slot
                Container(
                  width: 330,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF4D4D4D), Color(0xFF141414)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Container(width: 300, height: 5, color: Colors.black),
                ),
                AnimatedBuilder(
                  animation: _print,
                  builder: (context, child) {
                    // Thermal printers stutter: advance in little jerks.
                    final raw =
                        MediaQuery.disableAnimationsOf(context) ||
                            widget.game.data.reducedMotion
                        ? 1.0
                        : Curves.easeOut.transform(_print.value);
                    final jerky = raw >= 1
                        ? 1.0
                        : (raw * 24).floor() / 24 + (raw * 24 % 1) * 0.25 / 24;
                    return ClipRect(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        heightFactor: jerky.clamp(0.0, 1.0),
                        child: child,
                      ),
                    );
                  },
                  child: RepaintBoundary(
                    key: _paperKey,
                    child: _ReceiptPaper(
                      run: run,
                      printProgress: _print,
                      reducedMotion:
                          widget.game.data.reducedMotion ||
                          MediaQuery.disableAnimationsOf(context),
                    ),
                  ),
                ),
                if (!_hideButtons)
                  AnimatedBuilder(
                    animation: _print,
                    builder: (context, child) {
                      final ready =
                          _print.isCompleted ||
                          MediaQuery.disableAnimationsOf(context) ||
                          widget.game.data.reducedMotion;
                      return IgnorePointer(
                        ignoring: !ready,
                        child: ExcludeSemantics(
                          excluding: !ready,
                          child: Opacity(opacity: ready ? 1 : 0, child: child),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.only(top: 20),
                      child: Column(
                        children: [
                          ValueListenableBuilder<Uint8List?>(
                            valueListenable: widget.game.killCamPng,
                            builder: (context, png, _) => png == null
                                ? const SizedBox.shrink()
                                : Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: KillCamShareButton(png: png),
                                  ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              WoodButton(
                                'SHARE RECEIPT',
                                key: _shareKey,
                                width: _narrow(context) ? 148 : 165,
                                fontSize: 14,
                                icon: Icons.ios_share,
                                onTap: _share,
                              ),
                              const SizedBox(width: 10),
                              WoodButton(
                                'WEAPON SHOP',
                                width: _narrow(context) ? 136 : 150,
                                fontSize: 14,
                                onTap: () =>
                                    widget.game.openOverlay(YeehawGame.ovShop),
                              ),
                            ],
                          ),
                          if (_offersWaveOne) ...[
                            const SizedBox(height: 10),
                            WoodButton(
                              'START OVER · WAVE 1',
                              width: _narrow(context) ? 294 : 325,
                              fontSize: 14,
                              onTap: widget.game.startRun,
                            ),
                          ],
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              WoodButton(
                                'MENU',
                                width: 120,
                                fontSize: 14,
                                onTap: widget.game.quitToMenu,
                              ),
                              const SizedBox(width: 10),
                              GestureDetector(
                                onTap: () =>
                                    setState(() => _hideButtons = true),
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Text(
                                    'HIDE BUTTONS\nFOR SCREENSHOT',
                                    textAlign: TextAlign.center,
                                    style: YP.body(11, color: Colors.white70),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small phones (iPhone SE, 320 pt wide) need tighter buttons.
bool _narrow(BuildContext context) => MediaQuery.sizeOf(context).width < 350;

class _ReceiptPaper extends StatelessWidget {
  const _ReceiptPaper({
    required this.run,
    required this.printProgress,
    required this.reducedMotion,
  });
  final RunSummary run;
  final Animation<double> printProgress;
  final bool reducedMotion;

  Widget _rewardReveal(Widget child, {bool stamp = false}) {
    if (reducedMotion) return child;
    return AnimatedBuilder(
      animation: printProgress,
      child: child,
      builder: (context, child) {
        final progress = ((printProgress.value - 0.45) / 0.55)
            .clamp(0.0, 1.0)
            .toDouble();
        final eased = Curves.easeOutCubic.transform(progress);
        return Transform.scale(
          scale: stamp ? 1 + 0.08 * (1 - eased) : 1,
          child: Opacity(opacity: eased, child: child),
        );
      },
    );
  }

  static const _ink = Color(0xFF2A2421);
  static const _fatal = Color(0xFFB80F0A);
  static const _cols = 32;

  TextStyle _mono(double size, {Color color = _ink}) => TextStyle(
    fontFamily: YP.receipt,
    fontWeight: FontWeight.w700,
    fontSize: size,
    color: color,
    height: 1.35,
  );

  Widget _center(String text, double size, {Color color = _ink}) => SizedBox(
    width: double.infinity,
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: _mono(size, color: color),
    ),
  );

  Widget get _rule => _center('-' * _cols, 13);

  @override
  Widget build(BuildContext context) {
    final t = run.printedAt;
    final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final stamp =
        '${t.month}/${t.day}/${t.year % 100}  $hour:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
    return ClipPath(
      clipper: _ZigZagBottom(),
      child: Container(
        width: 316,
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 34),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFFFCFAF0),
              Color(0xFFEDE8D9),
              Color(0xFFF7F4E8),
              Color(0xFFE6E0CF),
            ],
            stops: [0, 0.35, 0.6, 1],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _center('YEEHAW PATTY DRIVE-THRU', 16),
                _center('ORDER #${run.orderNumber}  $stamp', 11),
                _rule,
                // The death, in one sentence. This is the receipt.
                _center(
                  'CAUSE OF DEATH',
                  11,
                  color: _ink.withValues(alpha: 0.7),
                ),
                const SizedBox(height: 6),
                Text(
                  run.epitaph.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: _mono(
                    19,
                    color: _fatal,
                  ).copyWith(fontWeight: FontWeight.bold, height: 1.25),
                ),
                const SizedBox(height: 8),
                _rule,
                if (run.isNewHighScore) ...[
                  _rewardReveal(
                    Semantics(
                      liveRegion: true,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(color: _fatal, width: 2),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Text(
                            'NEW PERSONAL BEST',
                            textAlign: TextAlign.center,
                            style: _mono(15, color: _fatal),
                          ),
                        ),
                      ),
                    ),
                    stamp: true,
                  ),
                  const SizedBox(height: 8),
                ],
                _center('WAVE ${run.wave}  ·  SCORE ${run.score}', 12),
                _rewardReveal(_center('+ ${run.gold} GREASY GOLD', 11)),
                if (run.weaponNote != null)
                  _rewardReveal(_center(run.weaponNote!, 11)),
                if (run.nextGoal != null) ...[
                  const SizedBox(height: 6),
                  _rewardReveal(
                    _center(
                      'NEXT: ${run.nextGoal}',
                      11,
                      color: _ink.withValues(alpha: 0.75),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                SizedBox(
                  height: 40,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < 44; i++)
                        Container(
                          width: (1 + (i * 7 + run.orderNumber) % 3).toDouble(),
                          margin: const EdgeInsets.only(right: 2),
                          color: _ink,
                        ),
                    ],
                  ),
                ),
                _center('0451866${run.orderNumber}', 10),
                if (run.traitor) ...[
                  const SizedBox(height: 16),
                  Center(
                    child: Transform.rotate(
                      angle: -0.08,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: _fatal.withValues(alpha: 0.85),
                            width: 3,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'TRAITOR TO THE\nDRIVE-THRU',
                          textAlign: TextAlign.center,
                          style: YP
                              .title(20, color: _fatal)
                              .copyWith(shadows: []),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Torn zig-zag bottom edge of the receipt.
class _ZigZagBottom extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    const tooth = 9.0;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - tooth);
    var x = size.width;
    var down = true;
    while (x > 0) {
      x = math.max(0, x - tooth);
      path.lineTo(x, down ? size.height : size.height - tooth);
      down = !down;
    }
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

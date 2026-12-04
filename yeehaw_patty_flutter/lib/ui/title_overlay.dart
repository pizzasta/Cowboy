import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../game/yeehaw_game.dart';
import 'theme.dart';

/// The Drive-Thru Menu title screen, over the live desert backdrop.
class TitleOverlay extends StatefulWidget {
  const TitleOverlay({super.key, required this.game});
  final YeehawGame game;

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

  @override
  State<TitleOverlay> createState() => _TitleOverlayState();
}

class _TitleOverlayState extends State<TitleOverlay> {
  late int _tip = math.Random().nextInt(TitleOverlay.tips.length);
  Timer? _tipTimer;
  int _logoTaps = 0;
  DateTime _lastLogoTap = DateTime(0);

  @override
  void initState() {
    super.initState();
    // Rotate the deadpan tips every few seconds.
    _tipTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (mounted) setState(() => _tip = (_tip + 1) % TitleOverlay.tips.length);
    });
  }

  @override
  void dispose() {
    _tipTimer?.cancel();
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
      widget.game.openSecretMenu();
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final data = game.data;
    final hour = game.clockHour();
    final flavor = TitleOverlay.flavorFor(hour);
    final night = TitleOverlay.isNight(hour);
    // Short phones (iPhone SE: 568 pt) get a compact header and no tip card,
    // so the main button is on screen without scrolling.
    final screenH = MediaQuery.sizeOf(context).height;
    final compact = screenH < 700;
    final showTip = screenH >= 620;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Late-night dusk wash over the desert
        if (night)
          const IgnorePointer(child: ColoredBox(color: Color(0x6610163A))),
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xB3000000),
                  Colors.transparent,
                  Colors.transparent,
                  Color(0x99000000),
                ],
                stops: [0, 0.35, 0.7, 1],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 12, 16, showTip ? 120 : 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: ListenableBuilder(
                  listenable: data,
                  builder: (context, _) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Patty's portrait sign + logo (tap it 5 times...)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _tapLogo,
                        child: Column(
                          children: [
                            Container(
                              width: compact ? 96 : 150,
                              height: compact ? 72 : 112,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const RadialGradient(
                                  colors: [
                                    Color(0xFFFFB347),
                                    Color(0xFF8A3A10),
                                  ],
                                ),
                                border: Border.all(
                                  color: YP.woodDark,
                                  width: 4,
                                ),
                              ),
                              child: const ClipOval(
                                child: ArtImage(
                                  'title_patty',
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'YEEHAW PATTY',
                              style: YP.title(
                                compact ? 32 : 40,
                                color: YP.gold,
                              ),
                            ),
                            Text(
                              'COWGIRL vs. CHEESEBURGER',
                              style: YP.body(14),
                            ),
                          ],
                        ),
                      ),
                      if (flavor != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          flavor,
                          textAlign: TextAlign.center,
                          style: YP.body(
                            13,
                            color: night ? const Color(0xFFFF7AD9) : YP.gold,
                          ),
                        ),
                      ],
                      SizedBox(height: compact ? 6 : 12),
                      _menuBoard(
                        data.highScore,
                        data.greasyGold,
                        data.equipped.title,
                      ),
                      SizedBox(height: compact ? 10 : 16),
                      NeonButton(
                        'PULL UP TO\nTHE WINDOW',
                        onTap: game.startRun,
                      ),
                      // Chapter checkpoints and Night Shift, once earned.
                      if (data.chapterReached.number > 1 ||
                          data.hasUnlockedNightShift) ...[
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (data.chapterReached.number > 1)
                              WoodButton(
                                'CHAPTERS',
                                width: 128,
                                onTap: () =>
                                    game.openOverlay(YeehawGame.ovChapters),
                              ),
                            if (data.chapterReached.number > 1 &&
                                data.hasUnlockedNightShift)
                              const SizedBox(width: 10),
                            if (data.hasUnlockedNightShift)
                              WoodButton(
                                'NIGHT SHIFT',
                                width: 128,
                                fontSize: 16,
                                onTap: game.startNightShift,
                              ),
                          ],
                        ),
                      ],
                      // Shift modifiers arrive after the first shift.
                      if (game.data.firstShiftDone) ...[
                        const SizedBox(height: 8),
                        _modifierChip(game),
                      ],
                      const SizedBox(height: 14),
                      WoodButton(
                        'WEAPON SHOP',
                        onTap: () => game.openOverlay(YeehawGame.ovShop),
                      ),
                      const SizedBox(height: 10),
                      _dailyButton(game),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          WoodButton(
                            'BADGES',
                            width: 128,
                            onTap: () => game.openOverlay(YeehawGame.ovBadges),
                          ),
                          const SizedBox(width: 10),
                          WoodButton(
                            'STATS',
                            width: 128,
                            onTap: () => game.openOverlay(YeehawGame.ovStats),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      WoodButton(
                        'SETTINGS',
                        icon: Icons.settings,
                        onTap: () => game.openOverlay(YeehawGame.ovSettings),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        // Secrets and hat unlocks announced on the menu (game banners would hide behind it)
        Positioned(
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
        ),
        // Randomized deadpan tip on a parchment scroll
        if (showTip)
          Positioned(
            left: 0,
            right: 0,
            bottom: MediaQuery.paddingOf(context).bottom + 14,
            child: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 300),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [YP.parchment, YP.parchmentDark],
                  ),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: YP.woodDark, width: 2),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black54,
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  child: Text(
                    TitleOverlay.tips[_tip],
                    key: ValueKey(_tip),
                    textAlign: TextAlign.center,
                    style: YP.body(13, color: YP.ink),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Shows the active shift modifiers; tap to change them.
  Widget _modifierChip(YeehawGame game) {
    final mods = game.data.activeModifiers;
    final label = mods.isEmpty
        ? 'SHIFT MODIFIERS: NONE'
        : 'SHIFT MODIFIERS: ${mods.length} ON · x${ShiftModifier.goldFor(mods).toStringAsFixed(1)} GOLD';
    return GestureDetector(
      onTap: () => game.openOverlay(YeehawGame.ovShiftModifiers),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: mods.isEmpty ? Colors.black45 : const Color(0xCC6A0E0A),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: mods.isEmpty ? YP.woodLight : YP.gold,
            width: 1.5,
          ),
        ),
        child: Text(label, style: YP.title(12, color: YP.parchment)),
      ),
    );
  }

  /// DAILY SPECIAL, with a gold dot while today's special is still unserved.
  Widget _dailyButton(YeehawGame game) {
    final served = game.data.dailyClaimed;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        WoodButton(
          'DAILY SPECIAL',
          onTap: () => game.openOverlay(YeehawGame.ovDaily),
        ),
        if (!served)
          Positioned(
            right: -4,
            top: -4,
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: YP.gold,
                shape: BoxShape.circle,
                border: Border.all(color: YP.woodDark, width: 2),
              ),
            ),
          ),
      ],
    );
  }

  /// The weathered fast-food menu board, listing your stats like menu items.
  Widget _menuBoard(int high, int gold, String weapon) {
    Widget row(String item, String price) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              item,
              style: YP.body(14, color: YP.ink),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            price,
            style: YP
                .body(14, color: YP.ink)
                .copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      decoration: BoxDecoration(
        color: YP.woodDark,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.black87, width: 3),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('FAST-FOOD DRIVE-THRU', style: YP.title(20)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [YP.parchment, YP.parchmentDark],
              ),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              children: [
                row('High Score Combo', '$high'),
                row('Greasy Gold (to go)', '$gold'),
                row('Today\'s Iron', weapon),
                row('Side Salad', 'DO NOT'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

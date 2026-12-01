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
  ];

  @override
  State<TitleOverlay> createState() => _TitleOverlayState();
}

class _TitleOverlayState extends State<TitleOverlay> {
  late final String _tip =
      TitleOverlay.tips[math.Random().nextInt(TitleOverlay.tips.length)];

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final data = game.data;
    return Stack(
      fit: StackFit.expand,
      children: [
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
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: ListenableBuilder(
                  listenable: data,
                  builder: (context, _) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Patty's portrait sign
                      Container(
                        width: 150,
                        height: 112,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const RadialGradient(
                            colors: [Color(0xFFFFB347), Color(0xFF8A3A10)],
                          ),
                          border: Border.all(color: YP.woodDark, width: 4),
                        ),
                        child: const ClipOval(
                          child: ArtImage('title_patty', fit: BoxFit.cover),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text('YEEHAW PATTY', style: YP.title(40, color: YP.gold)),
                      Text('COWGIRL vs. CHEESEBURGER', style: YP.body(14)),
                      const SizedBox(height: 12),
                      _menuBoard(
                        data.highScore,
                        data.greasyGold,
                        data.equipped.title,
                      ),
                      const SizedBox(height: 16),
                      NeonButton(
                        'PULL UP TO\nTHE WINDOW',
                        onTap: game.startRun,
                      ),
                      if (data.hasUnlockedNightShift) ...[
                        const SizedBox(height: 10),
                        WoodButton('SHIFT: ${YeehawGame.shiftNames[game.selectedShift]}',
                          onTap: () => setState(game.cycleShift)),
                      ],
                      const SizedBox(height: 10),
                      WoodButton(
                        'DAILY CHALLENGE',
                        onTap: () {
                          data.ensureDailyChallenge();
                          showDialog<void>(
                            context: context,
                            builder: (dialogContext) => StatefulBuilder(
                              builder: (context, refresh) => AlertDialog(
                                title: const Text('TODAY’S SHIFT ASSIGNMENT'),
                                content: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(data.dailyDescription),
                                    const SizedBox(height: 12),
                                    LinearProgressIndicator(value: data.dailyGoal > 0
                                      ? (data.dailyProgress / data.dailyGoal).clamp(0.0, 1.0).toDouble() : 0),
                                    Text('${data.dailyProgress} / ${data.dailyGoal}'),
                                    Text('Reward: ${data.dailyReward} Greasy Gold'),
                                    if (data.dailyClaimed) const Text('REWARD CLAIMED'),
                                  ],
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: !data.dailyClaimed && data.dailyProgress >= data.dailyGoal
                                      ? () {
                                          data.claimDailyReward();
                                          refresh(() {});
                                        } : null,
                                    child: const Text('CLAIM'),
                                  ),
                                  TextButton(
                                    onPressed: () => Navigator.of(dialogContext).pop(),
                                    child: const Text('CLOSE'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                      WoodButton(
                        'WEAPON SHOP',
                        onTap: () => game.openOverlay(YeehawGame.ovShop),
                      ),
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
        Positioned(
          left: 0,
          right: 0,
          bottom: MediaQuery.paddingOf(context).bottom + 14,
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 300),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
              child: Text(
                _tip,
                textAlign: TextAlign.center,
                style: YP.body(13, color: YP.ink),
              ),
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

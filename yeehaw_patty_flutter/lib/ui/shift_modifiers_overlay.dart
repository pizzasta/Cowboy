import 'package:material_ui/material_ui.dart';

import '../game/yeehaw_game.dart';
import 'theme.dart';

/// Pick house rules for the next shift. Each one pays a Greasy Gold bonus,
/// and every combination keeps its own high score.
class ShiftModifiersOverlay extends StatelessWidget {
  const ShiftModifiersOverlay({super.key, required this.game});
  final YeehawGame game;

  @override
  Widget build(BuildContext context) {
    final data = game.data;
    return OverlayScaffold(
      dim: 0.82,
      child: WoodPanel(
        title: 'SHIFT MODIFIERS',
        child: ListenableBuilder(
          listenable: data,
          builder: (context, _) {
            final mods = data.activeModifiers;
            final gold = ShiftModifier.goldFor(mods);
            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.72,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      data.hasCompletedTutorial
                          ? 'House rules for your next run. Mix and match.'
                          : 'Finish the tutorial first. Corporate insists.',
                      textAlign: TextAlign.center,
                      style: YP.body(13, color: YP.gold),
                    ),
                    const SizedBox(height: 10),
                    for (final m in ShiftModifier.values)
                      _row(m, mods.contains(m), data.hasCompletedTutorial),
                    const SizedBox(height: 6),
                    Text(
                      'GOLD BONUS x${gold.toStringAsFixed(1)}'
                      '${gold >= ShiftModifier.maxGoldMultiplier ? ' (MAX)' : ''}',
                      style: YP.title(18, color: YP.gold),
                    ),
                    Text(
                      'Best with these rules: ${data.bestFor(mods)}',
                      style: YP.body(13),
                    ),
                    const SizedBox(height: 12),
                    if (mods.isNotEmpty) ...[
                      WoodButton(
                        'CLEAR ALL',
                        fontSize: 16,
                        onTap: data.clearModifiers,
                      ),
                      const SizedBox(height: 8),
                    ],
                    WoodButton(
                      'DONE',
                      onTap: () =>
                          game.closeOverlay(YeehawGame.ovShiftModifiers),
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

  Widget _row(ShiftModifier m, bool on, bool enabled) {
    return GestureDetector(
      onTap: enabled
          ? () {
              game.haptics.tap();
              game.data.toggleModifier(m);
            }
          : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [YP.parchment, YP.parchmentDark],
            ),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: on ? YP.blood : YP.woodDark,
              width: on ? 3 : 2,
            ),
          ),
          child: Row(
            children: [
              Icon(
                on ? Icons.check_box : Icons.check_box_outline_blank,
                color: on ? YP.blood : YP.ink,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.title.toUpperCase(),
                      style: YP.title(13, color: YP.ink).copyWith(shadows: []),
                    ),
                    Text(m.description, style: YP.body(11, color: YP.ink)),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'x${m.goldMultiplier.toStringAsFixed(1)}\nGOLD',
                textAlign: TextAlign.center,
                style: YP.title(11, color: YP.blood).copyWith(shadows: []),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

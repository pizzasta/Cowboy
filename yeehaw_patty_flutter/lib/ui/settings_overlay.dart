import 'package:material_ui/material_ui.dart';

import '../game/tuning.dart';
import '../game/yeehaw_game.dart';
import 'theme.dart';

/// The funny Settings menu, styled as a wooden saloon sign.
class SettingsOverlay extends StatelessWidget {
  const SettingsOverlay({super.key, required this.game});
  final YeehawGame game;

  @override
  Widget build(BuildContext context) {
    final data = game.data;
    return OverlayScaffold(
      child: WoodPanel(
        title: 'SETTINGS',
        child: ListenableBuilder(
          listenable: data,
          builder: (context, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _slider(
                'Banjo Intensity',
                'Music',
                Icons.music_note,
                data.musicVolume,
                (v) => data.musicVolume = v,
              ),
              _slider(
                'Splat Volume',
                'SFX',
                Icons.volume_up,
                data.sfxVolume,
                (v) => data.sfxVolume = v,
              ),
              _toggle(
                'Phone Jiggle',
                'Haptics',
                Icons.vibration,
                data.haptics,
                (v) {
                  data.haptics = v;
                  game.haptics.tap();
                },
              ),
              _toggle(
                'No-Shake Mode',
                'For Playing in Public. Tap the gun ${Tuning.tapsToUnclog} times to unclog instead of shaking.',
                Icons.accessibility_new,
                data.noShakeMode,
                (v) => data.noShakeMode = v,
              ),
              const SizedBox(height: 14),
              Center(child: WoodButton('REPLAY LORE', onTap: game.replayIntro)),
              if (data.hasUnlockedNightShift) ...[
                const SizedBox(height: 10),
                Center(
                  child: WoodButton('REPLAY ENDING', onTap: game.replayEnding),
                ),
              ],
              // Secret endings you've found (no spoilers for ones you haven't).
              for (final e in Ending.values.skip(1))
                if (data.endingsSeen.contains(e.name)) ...[
                  const SizedBox(height: 10),
                  Center(
                    child: WoodButton(
                      'SECRET: ${e.title.toUpperCase()}',
                      fontSize: 16,
                      onTap: () => game.replayEnding(e),
                    ),
                  ),
                ],
              const SizedBox(height: 10),
              Center(
                child: WoodButton(
                  'CLOSE',
                  onTap: () => game.closeOverlay(YeehawGame.ovSettings),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _slider(
    String label,
    String sub,
    IconData icon,
    double value,
    ValueChanged<double> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(label, style: YP.title(20)),
              const SizedBox(width: 8),
              Icon(icon, color: YP.parchment, size: 20),
            ],
          ),
          Text(
            sub,
            style: YP.body(12, color: YP.parchment.withValues(alpha: 0.75)),
          ),
          Slider(
            value: value,
            onChanged: onChanged,
            activeColor: YP.gold,
            inactiveColor: YP.woodDark,
            label: '${(value * 100).round()}%',
          ),
        ],
      ),
    );
  }

  Widget _toggle(
    String label,
    String sub,
    IconData icon,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(child: Text(label, style: YP.title(20))),
                    const SizedBox(width: 8),
                    Icon(icon, color: YP.parchment, size: 20),
                  ],
                ),
                Text(
                  sub,
                  style: YP.body(
                    12,
                    color: YP.parchment.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: YP.parchment,
            activeTrackColor: const Color(0xFF3FA34D),
          ),
        ],
      ),
    );
  }
}

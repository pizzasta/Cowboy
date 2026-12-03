import 'package:material_ui/material_ui.dart';

import '../build_info.dart';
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
          builder: (context, _) => ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.72,
            ),
            child: SingleChildScrollView(
              child: Column(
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
                  _slider(
                    'Voices',
                    'Patty, Alvie and friends',
                    Icons.record_voice_over,
                    data.voiceVolume,
                    (v) => data.voiceVolume = v,
                  ),
                  _TestVoiceButton(game: game),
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
                  _slider(
                    'Screen Shake',
                    'Camera wobble',
                    Icons.vibration_outlined,
                    data.screenShakeScale,
                    (v) => data.screenShakeScale = v,
                  ),
                  _toggle(
                    'Reduced Flashing',
                    'Softer hit flashes',
                    Icons.flash_off,
                    data.reducedFlashing,
                    (v) => data.reducedFlashing = v,
                  ),
                  _toggle(
                    'High Visibility',
                    'Bold outlines on burgers and salads, calmer scenery',
                    Icons.visibility,
                    data.highVisibility,
                    (v) => data.highVisibility = v,
                  ),
                  _toggle(
                    'Reduced Motion',
                    'Calmer idle animation and wobble',
                    Icons.motion_photos_off_outlined,
                    data.reducedMotion,
                    (v) => data.reducedMotion = v,
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: WoodButton('REPLAY LORE', onTap: game.replayIntro),
                  ),
                  if (data.hasUnlockedNightShift) ...[
                    const SizedBox(height: 10),
                    Center(
                      child: WoodButton(
                        'REPLAY ENDING',
                        onTap: game.replayEnding,
                      ),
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
                  const SizedBox(height: 18),
                  Center(
                    child: TextButton(
                      onPressed: () => _confirmReset(context),
                      child: Text(
                        'Reset All Progress',
                        style: YP.body(13, color: const Color(0xFFFF9C8A)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  // Required credit for the voice model (CC BY 4.0).
                  Text(
                    'Voices synthesized with Piper using the LibriTTS-R '
                    'model (Koizumi et al., CC BY 4.0).',
                    textAlign: TextAlign.center,
                    style: YP.body(11, color: const Color(0xB3FFF1CF)),
                  ),
                  const SizedBox(height: 6),
                  // Which build this is (playtesters quote it in reports).
                  Text(
                    BuildInfo.label,
                    key: const Key('build-info'),
                    textAlign: TextAlign.center,
                    style: YP.body(11, color: const Color(0x99FFF1CF)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Two-step confirm: nothing is wiped unless the player says so twice.
  Future<void> _confirmReset(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: YP.parchment,
        title: Text('Reset All Progress?', style: YP.title(22, color: YP.ink)),
        content: Text(
          'Greasy Gold, weapons, hats, badges, endings, stats and high scores '
          'go back to zero. Your settings stay. This cannot be undone.',
          style: YP.body(14, color: YP.ink),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('KEEP MY STUFF', style: YP.body(14, color: YP.ink)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('RESET', style: YP.body(14, color: YP.blood)),
          ),
        ],
      ),
    );
    if (ok == true) await game.resetAllProgress();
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
              Flexible(child: Text(label, style: YP.title(20))),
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

/// Plays one of Alvie's lines at the current voice volume, with its
/// caption, so a player can check voices work (and hear the level) without
/// starting a run.
class _TestVoiceButton extends StatefulWidget {
  const _TestVoiceButton({required this.game});
  final YeehawGame game;

  static const file = 'vo_alvie_accounting';
  static const caption = 'ALVIE: Well, there goes accounting.';

  @override
  State<_TestVoiceButton> createState() => _TestVoiceButtonState();
}

class _TestVoiceButtonState extends State<_TestVoiceButton> {
  bool _showing = false;

  void _play() {
    final data = widget.game.data;
    widget.game.sound.playVoice(
      _TestVoiceButton.file,
      const Duration(milliseconds: 1400),
    );
    setState(() => _showing = true);
    Future<void>.delayed(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _showing = false);
    });
    if (data.voiceVolume <= 0) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Voices are at zero: slide them up.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          TextButton.icon(
            key: const Key('test-voice'),
            onPressed: _play,
            icon: const Icon(Icons.play_arrow, color: YP.parchment),
            label: Text('Test voice', style: YP.body(14, color: YP.parchment)),
          ),
          // The caption, for players who can't hear it.
          AnimatedOpacity(
            opacity: _showing ? 1 : 0,
            duration: const Duration(milliseconds: 150),
            child: Text(
              _TestVoiceButton.caption,
              textAlign: TextAlign.center,
              style: YP.body(13, color: const Color(0xFFFFE3A3)),
            ),
          ),
        ],
      ),
    );
  }
}

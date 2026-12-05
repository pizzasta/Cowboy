import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Web only: a one-tap card over the menu. Browsers block sound until the
/// player taps, so this tap opens the audio and the menu theme starts
/// before anyone presses PLAY.
class TapToStart extends StatelessWidget {
  const TapToStart({super.key, required this.onStart});
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Tap to start. Turns on sound.',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onStart,
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.72),
          child: Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 24),
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
              decoration: BoxDecoration(
                color: const Color(0xF0201008),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: YP.gold, width: 2),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'TAP TO SADDLE UP',
                    textAlign: TextAlign.center,
                    style: YP.title(25, color: YP.gold),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Best with sound on.\nOn an iPhone, flip the silent switch off.',
                    textAlign: TextAlign.center,
                    style: YP.body(14),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

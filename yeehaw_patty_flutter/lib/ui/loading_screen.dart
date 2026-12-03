import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Shown while the wagon unloads: the game's own lettering and colours, and
/// a few tips that change while you wait.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  static const tips = [
    'Burgers are the enemy. Salads are innocent. Do not shoot the salads.',
    'Clogged? Shake the phone. Or tap the gun, if you play in public.',
    'Alvie is on break. Alvie is always on break.',
    'Pet the cat between waves. He pretends not to like it.',
    'Linda from Corporate is just observing. Moo.',
    'Ketchup barrels go boom. Use responsibly.',
  ];

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  int _tip = DateTime.now().millisecond % LoadingScreen.tips.length;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 2600), (_) {
      if (mounted) {
        setState(() => _tip = (_tip + 1) % LoadingScreen.tips.length);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.of(context).disableAnimations;
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          radius: 1.1,
          colors: [Color(0xFF5A3418), Color(0xFF1A0E06)],
        ),
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'YEEHAW PATTY',
            textAlign: TextAlign.center,
            style: YP.title(34, color: YP.gold),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: 160,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: const LinearProgressIndicator(
                color: YP.gold,
                backgroundColor: Color(0xFF3A2210),
                minHeight: 6,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text("Unloadin' the wagon...", style: YP.body(16)),
          const SizedBox(height: 28),
          SizedBox(
            height: 64,
            child: AnimatedSwitcher(
              duration: still
                  ? Duration.zero
                  : const Duration(milliseconds: 400),
              child: Text(
                LoadingScreen.tips[_tip],
                key: ValueKey(_tip),
                textAlign: TextAlign.center,
                style: YP.body(13, color: const Color(0xCCFFF1CF)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

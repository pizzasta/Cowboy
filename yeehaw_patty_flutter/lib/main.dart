import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'game/game_data.dart';
import 'game/motion.dart';
import 'game/yeehaw_game.dart';
import 'ui/badges_overlay.dart';
import 'ui/death_receipt_overlay.dart';
import 'ui/drive_thru_gamble_overlay.dart';
import 'ui/daily_special_overlay.dart';
import 'ui/intercom_banner.dart';
import 'ui/secret_menu_overlay.dart';
import 'ui/shift_modifiers_overlay.dart';
import 'ui/intro_overlay.dart';
import 'ui/pause_overlay.dart';
import 'ui/settings_overlay.dart';
import 'ui/theme.dart';
import 'ui/title_overlay.dart';
import 'ui/stats_overlay.dart';
import 'ui/victory_ending_overlay.dart';
import 'ui/weapon_shop_overlay.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final data = await GameData.load();
  runApp(YeehawPattyApp(data: data));
}

class YeehawPattyApp extends StatelessWidget {
  const YeehawPattyApp({super.key, required this.data});
  final GameData data;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Yeehaw Patty',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: YP.gold,
        useMaterial3: true,
      ),
      home: GameScreen(data: data),
    );
  }
}

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.data});
  final GameData data;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late final YeehawGame game = YeehawGame(data: widget.data);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Auto-pause when the app goes to the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    game.appLifecycleChanged(state);
  }

  @override
  Widget build(BuildContext context) {
    game.updateSafeArea(MediaQuery.paddingOf(context));
    return PopScope(
      // Android Back during gameplay opens the Pause menu instead of closing the app.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (!game.handleBack()) SystemNavigator.pop();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        // A desktop browser or a landscape tablet gets the same portrait
        // playfield as a phone, centered: full-width it stretched burgers to
        // 360 px and sent curly fries across 1,400 px in a second.
        body: LayoutBuilder(
          builder: (context, box) => Center(
            child: SizedBox(
              width: math.min(box.maxWidth, box.maxHeight * maxPlayAspect),
              height: box.maxHeight,
              child: _playfield(),
            ),
          ),
        ),
      ),
    );
  }

  /// Widest playfield, as width / height (a tall phone is about 0.46).
  static const maxPlayAspect = 0.62;

  Widget _playfield() {
    return Builder(
      builder: (context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (e) =>
            game.pointerDown(e.localPosition, pointer: e.pointer),
        onPointerMove: (e) =>
            game.pointerMove(e.localPosition, e.localDelta, pointer: e.pointer),
        onPointerUp: (e) => game.pointerUp(e.localPosition, pointer: e.pointer),
        onPointerCancel: (e) => game.pointerCancel(pointer: e.pointer),
        child: Stack(
          children: [
            Positioned.fill(
              child: GameWidget<YeehawGame>(
                game: game,
                loadingBuilder: (_) => Container(
                  color: Colors.black,
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'YEEHAW PATTY',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: YP.gold,
                        ),
                      ),
                      const SizedBox(height: 24),
                      const SizedBox(
                        width: 120,
                        child: LinearProgressIndicator(color: YP.gold),
                      ),
                      const SizedBox(height: 16),
                      Text('Unloadin\' the wagon...', style: YP.body(16)),
                    ],
                  ),
                ),
                overlayBuilderMap: {
                  YeehawGame.ovIntro: (_, g) => IntroOverlay(game: g),
                  YeehawGame.ovTitle: (_, g) =>
                      _MenuEntrance(child: TitleOverlay(game: g)),
                  YeehawGame.ovPause: (_, g) =>
                      _MenuEntrance(child: PauseOverlay(game: g)),
                  YeehawGame.ovGamble: (_, g) =>
                      _MenuEntrance(child: DriveThruGambleOverlay(game: g)),
                  YeehawGame.ovReceipt: (_, g) =>
                      _MenuEntrance(child: DeathReceiptOverlay(game: g)),
                  YeehawGame.ovShop: (_, g) =>
                      _MenuEntrance(child: WeaponShopOverlay(game: g)),
                  YeehawGame.ovBadges: (_, g) =>
                      _MenuEntrance(child: BadgesOverlay(game: g)),
                  YeehawGame.ovSettings: (_, g) =>
                      _MenuEntrance(child: SettingsOverlay(game: g)),
                  YeehawGame.ovVictory: (_, g) => VictoryEndingOverlay(game: g),
                  YeehawGame.ovStats: (_, g) =>
                      _MenuEntrance(child: StatsOverlay(game: g)),
                  YeehawGame.ovDaily: (_, g) =>
                      _MenuEntrance(child: DailySpecialOverlay(game: g)),
                  YeehawGame.ovSecret: (_, g) =>
                      _MenuEntrance(child: SecretMenuOverlay(game: g)),
                  YeehawGame.ovShiftModifiers: (_, g) =>
                      _MenuEntrance(child: ShiftModifiersOverlay(game: g)),
                },
              ),
            ),
            IntercomBanner(
              line: game.intercom,
              reducedFlashing: () => game.data.reducedFlashing,
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuEntrance extends StatelessWidget {
  const _MenuEntrance({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations || MotionPrefs.reduced) {
      return child;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 6 * (1 - value)),
          transformHitTests: false,
          child: child,
        ),
      ),
    );
  }
}

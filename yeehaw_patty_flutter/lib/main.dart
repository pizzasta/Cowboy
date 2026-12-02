import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'game/game_data.dart';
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
import 'ui/rate_prompt_overlay.dart';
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
        body: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (e) => game.pointerDown(e.localPosition),
          onPointerMove: (e) => game.pointerMove(e.localPosition, e.localDelta),
          onPointerUp: (e) => game.pointerUp(e.localPosition),
          onPointerCancel: (e) => game.pointerUp(e.localPosition),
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
                        const Text('YEEHAW PATTY', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: YP.gold)),
                        const SizedBox(height: 24),
                        const SizedBox(width: 120, child: LinearProgressIndicator(color: YP.gold)),
                        const SizedBox(height: 16),
                        Text('Unloadin\' the wagon...', style: YP.body(16)),
                      ],
                    ),
                  ),
                  overlayBuilderMap: {
                    YeehawGame.ovIntro: (_, g) => IntroOverlay(game: g),
                    YeehawGame.ovTitle: (_, g) => TitleOverlay(game: g),
                    YeehawGame.ovPause: (_, g) => PauseOverlay(game: g),
                    YeehawGame.ovGamble: (_, g) =>
                        DriveThruGambleOverlay(game: g),
                    YeehawGame.ovReceipt: (_, g) =>
                        DeathReceiptOverlay(game: g),
                    YeehawGame.ovShop: (_, g) => WeaponShopOverlay(game: g),
                    YeehawGame.ovBadges: (_, g) => BadgesOverlay(game: g),
                    YeehawGame.ovSettings: (_, g) => SettingsOverlay(game: g),
                    YeehawGame.ovVictory: (_, g) =>
                        VictoryEndingOverlay(game: g),
                    YeehawGame.ovStats: (_, g) => StatsOverlay(game: g),
                    YeehawGame.ovRate: (_, g) => RatePromptOverlay(game: g),
                    YeehawGame.ovDaily: (_, g) => DailySpecialOverlay(game: g),
                    YeehawGame.ovSecret: (_, g) => SecretMenuOverlay(game: g),
                    YeehawGame.ovShiftModifiers: (_, g) =>
                        ShiftModifiersOverlay(game: g),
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
      ),
    );
  }
}

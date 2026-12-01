import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'components/effects.dart';
import 'components/game_text.dart';
import 'components/target.dart';
import 'game_data.dart';
import 'haptics.dart';
import 'sound_manager.dart';
import 'sprite_loader.dart';
import 'tuning.dart';

enum GamePhase {
  loading,
  menu,
  tutorial,
  playing,
  gamble,
  paused,
  cutscene,
  gameOver,
}

enum WavePart { regular, bossWarning, managersSpecial, angryCustomer, cleared }

enum DeathCause { classic, doubleBacon, boss, salad, customer, unknown }

/// Everything the Death Receipt needs to print.
class RunSummary {
  RunSummary({
    required this.score,
    required this.gold,
    required this.highScore,
    required this.isNewHighScore,
    required this.epitaph,
    required this.lines,
    required this.newBadges,
    required this.wave,
    required this.review,
    required this.reviewer,
  }) : orderNumber = 1000 + math.Random().nextInt(9000),
       printedAt = DateTime.now();

  final int score;
  final int gold;
  final int highScore;
  final bool isNewHighScore;
  final String epitaph;
  final List<ReceiptLine> lines;
  final List<Badge> newBadges;
  final int wave;
  final String review;
  final String reviewer;
  final int orderNumber;
  final DateTime printedAt;
}

class ReceiptLine {
  const ReceiptLine(this.item, this.price, {this.fatal = false});
  final String item;
  final String price;
  final bool fatal;
}

class YeehawGame extends FlameGame {
  YeehawGame({required this.data});

  final GameData data;
  final GameArt art = GameArt.instance;
  final SoundManager sound = SoundManager.instance;
  final Haptics haptics = Haptics.instance;
  final math.Random _rng = math.Random();

  // Overlay names (wired up in main.dart)
  static const ovIntro = 'intro';
  static const ovTitle = 'title';
  static const ovPause = 'pause';
  static const ovShop = 'shop';
  static const ovSettings = 'settings';
  static const ovBadges = 'badges';
  static const ovGamble = 'gamble';
  static const ovReceipt = 'receipt';
  static const ovVictory = 'victory';
  static const ovStats = 'stats';
  static const ovRate = 'rate';

  // 5-star polish pack
  bool lowBatteryOutlaw = false;
  double _goldAccum = 0;
  int _alviePets = 0;
  double _lastAlviePet = -10;
  double _alvieBounce = 0;
  bool alvieCool = false; // tiny sunglasses
  int _livesAtFeverStart = 0;
  double? _ratePromptIn;

  /// Short messages for the title screen (where game banners would be hidden behind the menu).
  final ValueNotifier<String?> toast = ValueNotifier<String?>(null);
  double _toastTimer = 0;

  /// The wave whose boss ends the story ("Justice Was Served").
  static const finalWave = 10;

  /// True when the victory overlay was opened from Settings ("Replay Ending").
  bool victoryReplay = false;
  bool get nightShift => wave > finalWave;

  GamePhase phase = GamePhase.loading;
  EdgeInsets safeArea = EdgeInsets.zero;
  RunSummary? lastRun;

  // Layout
  Size get screen => Size(size.x, size.y);
  Rect _bgRect = Rect.zero;
  double horizonY = 0, groundY = 0, vanishX = 0;
  double pattyWidth = 160;

  // Scene
  final List<Target> targets = [];
  final List<Debris> debris = [];
  final List<Splat> splats = [];
  final List<Popup> popups = [];
  final List<GameBanner> banners = [];
  final List<Tracer> tracers = [];
  final List<MuzzleFlash> flashes = [];
  final List<RanchGlob> ranchGlobs = [];
  final List<Smudge> smudges = [];
  final List<Dust> dust = [];

  // Time
  double realTime = 0;
  double timeScale = 1;
  double _shakeAmount = 0, _shakeTime = 0;
  Offset _shakeOffset = Offset.zero;
  double vignette = 0;
  double letterbox = 0;
  bool _letterboxWanted = false;
  double sepia = 0;
  double deathPan = 0;
  double _attractTimer = 3;

  // Run
  Weapon weapon = Weapon.rustySixShooter;
  int score = 0;
  int goldEarned = 0;
  int lives = Tuning.startingLives;
  int streak = 0;
  int wave = 0;
  double elapsed = 0;
  double waveClock = 0;
  double spawnTimer = 1.2;
  WavePart wavePart = WavePart.regular;
  double _partTimer = 0;
  double? gameOverCountdown;
  DeathCause lastDeathCause = DeathCause.unknown;
  double lastShotTime = -1;
  double shootPose = 0;
  double highNoonRemaining = 0;
  double feverRemaining = 0;
  double feverBg = 0;
  bool get isHighNoon => highNoonRemaining > 0;
  bool get isFever => feverRemaining > 0;
  int get multiplier => isFever ? Tuning.feverMultiplier : (isHighNoon ? 2 : 1);

  // Boss waves
  Target? boss;
  Target? customer;
  int customerThrowsLeft = 0;
  int customerThrowTotal = 0;
  int customerShotDown = 0;
  double customerThrowTimer = 0;
  bool customerLeaving = false;
  int complaints = 0;
  int complaintsThisWave = 0;

  // Clog heat meter
  double heat = 0;
  bool clogged = false;
  double unclogProgress = 0;
  double _lastShake = -1;
  StreamSubscription<UserAccelerometerEvent>? _accel;
  bool _sensorAlive = false;
  double _clogStartedAt = 0;
  double _sputterTimer = 0;
  bool _unclogByShake = false;

  // Frozen weapon (ice cream)
  double frozen = 0;

  // Ice cream machine
  Target? machine;
  Target? machineSwitch;
  double? iceCreamAt;
  double machineLife = 0, machineSprayTimer = 0, machineSmokeTimer = 0;
  bool get machineActive => machine != null && !machine!.dead;

  // Drive-thru speaker gamble
  bool supersized = false;
  bool _pendingSupersize = false;
  bool _pendingRevenge = false;
  int revengeSaladsLeft = 0;
  double _revengeTimer = 0;
  double get pace => supersized ? Tuning.supersizePace : 1;

  // Tutorial
  int tutorialStep = 0;
  String? tutorialText;
  double _tutorialTimer = 0;
  Target? _tutorialTarget;

  // Achievements + receipt stats
  bool shotASalad = false;
  final List<Badge> badgesThisRun = [];
  final Map<TargetKind, int> kills = {};
  final Map<TargetKind, int> earnedBy = {};
  int saladsShot = 0,
      ranchOnLens = 0,
      customersShot = 0,
      complaintsTotal = 0,
      unclogs = 0,
      freezes = 0;
  bool customerCalmed = false;

  double _scrubSound = 0;

  // ------------------------------------------------------------------
  // Lifecycle
  // ------------------------------------------------------------------

  @override
  Future<void> onLoad() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assetList = manifest.listAssets();
    await art.load(images, assetList);
    await sound.init(data, assetList);
    Haptics.instance.data = data;
    _layout();
    for (var i = 0; i < 26; i++) {
      dust.add(Dust(screen, near: i < 4));
    }
    phase = GamePhase.menu;
    sound.startMusic();
    overlays.add(data.hasSeenIntro ? ovTitle : ovIntro);
    const demo = String.fromEnvironment('YP_DEMO');
    if (demo.isNotEmpty) _runDemo(demo);
  }

  /// Demo mode for screenshots / App Store previews:
  ///   flutter run --dart-define=YP_DEMO=victory   (or night, gamble, customer, machine, fever, receipt)
  /// Does nothing in normal builds.
  void _runDemo(String demo) {
    data.markIntroSeen();
    data.markTutorialComplete();
    overlays.remove(ovIntro);
    switch (demo) {
      case 'stats':
        data.bump(Stat.burgersBlasted, 14204);
        data.bump(Stat.saladsShot, 83);
        data.bump(Stat.bottlesShaken, 1942);
        data.bump(Stat.ranchWiped, 308);
        data.recordWave(17);
        data.recordRun(score: 124300, gold: 0);
        overlays.add(ovStats);
        return;
      case 'alvie':
        overlays.add(ovTitle);
        for (var i = 0; i < Tuning.alviePetsForSecret; i++) {
          _petAlvie();
        }
        return;
      case 'shop_hats':
        for (final h in Hat.values) {
          data.unlockHat(h);
        }
        data.equipHat(Hat.paperCrown);
        overlays.add(ovShop);
        return;
    }
    startRun();
    switch (demo) {
      case 'victory':
        wave = finalWave;
        score = 4210;
        goldEarned = 96;
        _startVictory();
      case 'night':
        _beginWave(finalWave + 1, subtitle: 'NIGHT SHIFT. 2X GREASY GOLD.');
      case 'gamble':
        _showGamble();
      case 'customer':
        wave = 2;
        wavePart = WavePart.angryCustomer;
        _spawnCustomer();
      case 'machine':
        wave = 3;
        _startIceCreamMachine();
      case 'fever':
        _startFever();
      case 'hats':
        data.unlockHat(Hat.paperCrown);
        data.equipHat(Hat.paperCrown);
        _unlockHat(Hat.tinFoil);
      case 'battery':
        lowBatteryOutlaw = true;
        banners.add(
          GameBanner(
            '⚡ LOW BATTERY OUTLAW! ⚡',
            subtitle: '(Battery at 12%) 1.5x GREASY GOLD ACTIVE!',
            size: 24,
            color: const Color(0xFFFFCC4D),
            duration: 30,
            yFraction: 0.24,
            band: const Color(0xFF2A1A05),
          ),
        );
      case 'rate':
        score = 310;
        lastDeathCause = DeathCause.classic;
        for (var i = 0; i < Tuning.ratePromptAfterRuns - 1; i++) {
          data.completeRun();
        }
        _finishGameOver();
      case 'receipt':
        wave = 4;
        score = 635;
        goldEarned = 38;
        kills.addAll({
          TargetKind.classic: 14,
          TargetKind.curlyFry: 3,
          TargetKind.boss: 1,
        });
        earnedBy.addAll({
          TargetKind.classic: 140,
          TargetKind.curlyFry: 150,
          TargetKind.boss: 250,
        });
        ranchOnLens = 1;
        unclogs = 2;
        saladsShot = 1;
        lastDeathCause = DeathCause.salad;
        _finishGameOver();
    }
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (art.isLoaded) _layout();
  }

  void _layout() {
    final w = size.x, h = size.y;
    if (w < 2 || h < 2) return;
    final bg = art['bg_desert_sunset'];
    final s = math.max(w / bg.width, h / bg.height);
    final bw = bg.width * s, bh = bg.height * s;
    _bgRect = Rect.fromLTWH((w - bw) / 2, (h - bh) / 2, bw, bh);
    final custom = art.hasCustom('bg_desert_sunset');
    horizonY =
        _bgRect.top +
        bh *
            (custom ? Tuning.horizonFromTop : Tuning.placeholderHorizonFromTop);
    vanishX =
        _bgRect.left +
        bw * (custom ? Tuning.roadVanishX : Tuning.placeholderRoadVanishX);
    pattyWidth = math.min(w * 0.46, 240);
    groundY = _pattyFeet - _pattyHeight * 0.5;
  }

  double get _pattyFeet => size.y - safeArea.bottom - 6;
  double get _pattyHeight {
    final img = art['patty_idle'];
    return pattyWidth * img.height / img.width;
  }

  void updateSafeArea(EdgeInsets insets) {
    if (insets == safeArea) return;
    safeArea = insets;
    if (art.isLoaded) _layout();
  }

  Offset get muzzle => Offset(
    size.x / 2 + pattyWidth * Tuning.muzzleX,
    _pattyFeet - _pattyHeight * Tuning.muzzleY,
  );

  // ------------------------------------------------------------------
  // Flow control (called from the Flutter overlays)
  // ------------------------------------------------------------------

  void finishIntro() {
    data.markIntroSeen();
    overlays.remove(ovIntro);
    if (phase == GamePhase.menu) overlays.add(ovTitle);
  }

  void replayIntro() {
    overlays.remove(ovSettings);
    overlays.remove(ovTitle);
    overlays.add(ovIntro);
  }

  void startRun() {
    for (final o in [
      ovTitle,
      ovReceipt,
      ovShop,
      ovBadges,
      ovSettings,
      ovPause,
      ovGamble,
      ovVictory,
    ]) {
      overlays.remove(o);
    }
    haptics.tap();
    weapon = data.equipped;
    targets.clear();
    debris.clear();
    splats.clear();
    popups.clear();
    banners.clear();
    ranchGlobs.clear();
    smudges.clear();
    _stopShakeSensor();
    score = 0;
    goldEarned = 0;
    _goldAccum = 0;
    _ratePromptIn = null;
    _checkBattery();
    lives = Tuning.startingLives;
    streak = 0;
    wave = 0;
    elapsed = 0;
    highNoonRemaining = 0;
    feverRemaining = 0;
    sound.setFever(false);
    gameOverCountdown = null;
    lastDeathCause = DeathCause.unknown;
    heat = 0;
    clogged = false;
    frozen = 0;
    boss = null;
    customer = null;
    machine = null;
    machineSwitch = null;
    complaints = 0;
    supersized = false;
    _pendingSupersize = false;
    _pendingRevenge = false;
    revengeSaladsLeft = 0;
    shotASalad = false;
    badgesThisRun.clear();
    kills.clear();
    earnedBy.clear();
    saladsShot = ranchOnLens = customersShot = complaintsTotal = unclogs =
        freezes = 0;
    customerCalmed = false;
    deathPan = 0;
    _letterboxWanted = false;
    sound.duckMusic(false);

    if (!data.hasCompletedTutorial) {
      phase = GamePhase.tutorial;
      _startTutorialStep(1);
    } else {
      phase = GamePhase.playing;
      _beginWave(1);
    }
  }

  void pause() {
    if (phase != GamePhase.playing && phase != GamePhase.tutorial) return;
    _phaseBeforePause = phase;
    phase = GamePhase.paused;
    sound.duckMusic(true);
    overlays.add(ovPause);
  }

  GamePhase _phaseBeforePause = GamePhase.playing;

  void resume() {
    if (phase != GamePhase.paused) return;
    overlays.remove(ovPause);
    overlays.remove(ovSettings);
    phase = _phaseBeforePause;
    sound.duckMusic(false);
  }

  void quitToMenu() {
    for (final o in [
      ovPause,
      ovReceipt,
      ovGamble,
      ovShop,
      ovSettings,
      ovBadges,
      ovVictory,
    ]) {
      overlays.remove(o);
    }
    _stopShakeSensor();
    targets.clear();
    ranchGlobs.clear();
    smudges.clear();
    banners.clear();
    feverRemaining = 0;
    highNoonRemaining = 0;
    sound.setFever(false);
    sound.duckMusic(false);
    _letterboxWanted = false;
    deathPan = 0;
    phase = GamePhase.menu;
    overlays.add(ovTitle);
  }

  void openOverlay(String name) {
    haptics.tap();
    overlays.add(name);
  }

  void closeOverlay(String name) {
    haptics.tap();
    overlays.remove(name);
  }

  /// Android Back button. Returns true if the game handled it.
  bool handleBack() {
    for (final o in [ovRate, ovShop, ovSettings, ovBadges, ovStats]) {
      if (overlays.isActive(o)) {
        closeOverlay(o);
        return true;
      }
    }
    if (overlays.isActive(ovIntro)) {
      finishIntro();
      return true;
    }
    switch (phase) {
      case GamePhase.playing:
      case GamePhase.tutorial:
        pause();
        return true;
      case GamePhase.paused:
        resume();
        return true;
      case GamePhase.gameOver:
        quitToMenu();
        return true;
      case GamePhase.gamble:
      case GamePhase.cutscene:
        return true; // you have to answer the speaker / watch the ending
      case GamePhase.menu:
      case GamePhase.loading:
        return false;
    }
  }

  // ------------------------------------------------------------------
  // Waves
  // ------------------------------------------------------------------

  void _beginWave(int n, {String? subtitle}) {
    wave = n;
    data.recordWave(n);
    waveClock = 0;
    wavePart = WavePart.regular;
    spawnTimer = 1.0;
    supersized = _pendingSupersize;
    _pendingSupersize = false;
    if (_pendingRevenge) {
      revengeSaladsLeft = Tuning.revengeSalads;
      _revengeTimer = 1.0;
      _pendingRevenge = false;
    }
    iceCreamAt =
        (n >= Tuning.iceCreamFromWave &&
            _rng.nextDouble() < Tuning.iceCreamChancePerWave)
        ? rand(6, 16)
        : null;
    banners.add(
      GameBanner(
        'WAVE $n',
        subtitle: supersized ? 'SUPERSIZED. 3X GREASY GOLD.' : subtitle,
        font: GameText.western,
        size: 46,
        duration: 1.1,
        color: supersized ? const Color(0xFFFFCC4D) : const Color(0xFFFFFFFF),
      ),
    );
  }

  void _updateWave(double dt) {
    switch (wavePart) {
      case WavePart.regular:
        if (!machineActive) waveClock += dt;
        if (iceCreamAt != null && waveClock >= iceCreamAt! && !isFever) {
          iceCreamAt = null;
          _startIceCreamMachine();
        }
        if (waveClock >= Tuning.waveLength && !machineActive) {
          wavePart = WavePart.bossWarning;
          _partTimer = Tuning.bossWarning;
          if (_customerWave) {
            _announceCustomer();
          } else {
            _announceBoss();
          }
        }
      case WavePart.bossWarning:
        _partTimer -= dt;
        if (_partTimer <= 0) {
          if (_customerWave) {
            _spawnCustomer();
            wavePart = WavePart.angryCustomer;
          } else {
            _spawnBoss();
            wavePart = WavePart.managersSpecial;
          }
        }
      case WavePart.managersSpecial:
        if (boss == null || boss!.dead) {
          boss = null;
          _waveCleared();
        }
      case WavePart.angryCustomer:
        _updateCustomer(dt);
      case WavePart.cleared:
        _partTimer -= dt;
        if (_partTimer <= 0 && gameOverCountdown == null) {
          if (wave == finalWave && !data.hasUnlockedNightShift) {
            _startVictory();
          } else {
            _showGamble();
          }
        }
    }
  }

  /// Wave 10's boss is always the Triple-Decker: the finale.
  bool get _customerWave => wave.isEven && wave != finalWave;

  // ------------------------------------------------------------------
  // Wave 10 victory: "Justice Was Served" -> Night Shift
  // ------------------------------------------------------------------

  void _startVictory() {
    phase = GamePhase.cutscene;
    data.unlockNightShift();
    victoryReplay = false;
    sound.stopMusic(); // the chaos cuts to dead silence
    overlays.add(ovVictory);
  }

  /// KEEP BLASTING: straight into Wave 11, streak intact, Night Shift on.
  void keepBlasting() {
    overlays.remove(ovVictory);
    phase = GamePhase.playing;
    sound.startMusic();
    sound.duckMusic(false);
    _beginWave(finalWave + 1, subtitle: 'NIGHT SHIFT. 2X GREASY GOLD.');
  }

  /// CASH OUT: bank the run and ride home to the title screen.
  void cashOut() {
    data.recordRun(score: score, gold: goldEarned);
    data.completeRun();
    sound.startMusic();
    quitToMenu();
  }

  void replayEnding() {
    overlays.remove(ovSettings);
    victoryReplay = true;
    sound.stopMusic();
    overlays.add(ovVictory);
  }

  void closeReplayedEnding() {
    overlays.remove(ovVictory);
    victoryReplay = false;
    sound.startMusic();
  }

  void _waveCleared() {
    if (!shotASalad && wave >= Tuning.paperCrownWaves) {
      _unlockHat(Hat.paperCrown);
    }
    wavePart = WavePart.cleared;
    _partTimer = 1.8;
    supersized = false;
  }

  void _showGamble() {
    phase = GamePhase.gamble;
    sound.play(Sfx.speakerCrackle);
    haptics.tap();
    overlays.add(ovGamble);
  }

  /// Called by the drive-thru speaker overlay.
  void answerSupersize(bool yes) {
    overlays.remove(ovGamble);
    phase = GamePhase.playing;
    if (yes) {
      _pendingSupersize = true;
      sound.play(Sfx.speakerCrackle, rate: 1.3);
      haptics.success();
    } else {
      _pendingRevenge = true;
      sound.play(Sfx.speakerSigh);
      haptics.warning();
      banners.add(
        GameBanner(
          '*sigh* "Suit yourself..."',
          font: GameText.deadpan,
          size: 28,
          duration: 1.4,
          yFraction: 0.32,
        ),
      );
    }
    _beginWave(wave + 1);
  }

  // ------------------------------------------------------------------
  // Tutorial
  // ------------------------------------------------------------------

  void _startTutorialStep(int step) {
    tutorialStep = step;
    _tutorialTimer = 0;
    final w = size.x;
    switch (step) {
      case 1:
        tutorialText = '*kssshh* STEP 1: Tap the burger. Do not hesitate.';
        final t =
            _makeTarget(
                TargetKind.classic,
                'burger_classic',
                w * 0.27,
                motion: Motion.road,
              )
              ..startX = vanishX
              ..endX = w / 2
              ..duration = 7
              ..minScale = 0.4;
        t.x = vanishX;
        t.y = horizonY;
        t.scale = t.minScale;
        targets.add(t);
        _tutorialTarget = t;
      case 2:
        tutorialText =
            "*krrk* STEP 2: Do NOT shoot the salad. We don't do that here.";
        final t =
            _makeTarget(
                TargetKind.salad,
                'hazard_soggy_salad',
                w * 0.3,
                motion: Motion.zip,
              )
              ..speed = w / 7
              ..baseY = size.y * 0.45
              ..amplitude = 10
              ..frequency = 2;
        t.x = -t.baseWidth;
        t.y = t.baseY;
        targets.add(t);
        _tutorialTarget = t;
      case 3:
        tutorialText = data.noShakeMode
            ? '*bzzt* STEP 3: Clogged! Tap ${Tuning.tapsToUnclog} times to unclog. (No-Shake Mode)'
            : '*bzzt* STEP 3: Shake your phone like a stubborn Heinz bottle.';
        _clog();
    }
  }

  void _updateTutorial(double dt) {
    _tutorialTimer += dt;
    final t = _tutorialTarget;
    switch (tutorialStep) {
      case 1:
        if (t != null && t.dead && _tutorialTimer > 0) {
          _tutorialTarget = null;
          _tutorialTimer = -0.8; // short beat before step 2
        }
        if (_tutorialTarget == null && _tutorialTimer >= 0) {
          _startTutorialStep(2);
        }
      case 2:
        if (t != null && !t.dead && _tutorialTimer >= 2.5) {
          t.kill(DeathStyle.fade);
          _tutorialTarget = null;
          banners.add(
            GameBanner(
              'Good.',
              font: GameText.deadpan,
              size: 44,
              duration: 0.9,
            ),
          );
          haptics.success();
          _tutorialTimer = -0.9;
        }
        if (_tutorialTarget == null && _tutorialTimer >= 0) {
          _startTutorialStep(3);
        }
      case 3:
        break; // advanced by _unclog()
    }
  }

  void _finishTutorial() {
    tutorialText = null;
    tutorialStep = 0;
    data.markTutorialComplete();
    phase = GamePhase.playing;
    _beginWave(1, subtitle: "YOU'RE READY, PARTNER.");
  }

  // ------------------------------------------------------------------
  // Update loop
  // ------------------------------------------------------------------

  @override
  void update(double dt) {
    super.update(dt);
    if (!art.isLoaded) return;
    dt = dt.clamp(0.0, 1 / 20);
    realTime += dt;

    for (final d in dust) {
      d.update(dt, screen);
    }
    if (_alvieBounce > 0) _alvieBounce = math.max(0, _alvieBounce - dt * 4);
    if (_toastTimer > 0) {
      _toastTimer -= dt;
      if (_toastTimer <= 0) toast.value = null;
    }

    final frozenPhase =
        phase == GamePhase.paused ||
        phase == GamePhase.gamble ||
        phase == GamePhase.cutscene;
    if (frozenPhase) return;

    // Slow-mo, sepia, letterbox, fever crossfade
    final wantScale = isHighNoon
        ? Tuning.highNoonTimeScale
        : (tutorialStep == 1 ? 0.5 : 1.0);
    timeScale += (wantScale - timeScale) * math.min(1, dt * 8);
    final gdt = dt * timeScale;
    sepia += ((isHighNoon && !isFever ? 1 : 0) - sepia) * math.min(1, dt * 5);
    final lbWant = (_letterboxWanted || isHighNoon) ? 1.0 : 0.0;
    letterbox += (lbWant - letterbox) * math.min(1, dt * 7);
    feverBg += ((isFever ? 1 : 0) - feverBg) * math.min(1, dt * 4);
    if (vignette > 0) vignette = math.max(0, vignette - dt * 1.8);
    if (shootPose > 0) shootPose -= dt;
    if (frozen > 0) frozen = math.max(0, frozen - dt);
    _updateShake(dt);

    debris.removeWhere((d) => !d.update(gdt));
    splats.removeWhere((s) => !s.update(dt));
    popups.removeWhere((p) => !p.update(dt));
    banners.removeWhere((b) => !b.update(dt));
    tracers.removeWhere((t) => !t.update(dt));
    flashes.removeWhere((f) => !f.update(dt));
    for (final s in smudges) {
      s.life -= dt;
    }
    smudges.removeWhere((s) => s.life <= 0);
    for (final g in ranchGlobs) {
      g.age += dt;
      if (g.age > 25) g.opacity -= dt; // eventually it slides off on its own
    }
    ranchGlobs.removeWhere((g) => g.opacity <= 0.08);

    if (phase == GamePhase.menu) {
      _updateAttractMode(dt);
      _updateTargets(gdt);
      return;
    }
    if (phase == GamePhase.gameOver) {
      if (_ratePromptIn != null) {
        _ratePromptIn = _ratePromptIn! - dt;
        if (_ratePromptIn! <= 0) {
          _ratePromptIn = null;
          if (overlays.isActive(ovReceipt) && !data.ratePromptDone) {
            overlays.add(ovRate);
          }
        }
      }
      deathPan += (60 - deathPan) * math.min(1, dt * 2);
      return;
    }

    if (gameOverCountdown != null) {
      gameOverCountdown = gameOverCountdown! - dt;
      _updateTargets(gdt);
      if (gameOverCountdown! <= 0) _finishGameOver();
      return;
    }

    elapsed += gdt;
    _updateHeat(dt);
    if (isHighNoon) {
      highNoonRemaining -= dt;
      if (highNoonRemaining <= 0) highNoonRemaining = 0;
    }
    if (isFever) {
      feverRemaining -= dt;
      if (feverRemaining <= 0) {
        _endFever();
        // Survived the whole hallucination without losing a hat
        if (lives == _livesAtFeverStart && gameOverCountdown == null) {
          _unlockHat(Hat.tinFoil);
        }
      }
    }

    if (phase == GamePhase.tutorial) {
      _updateTutorial(gdt);
    } else {
      _updateWave(gdt);
      _updateSpawning(gdt);
      _updateRevengeSalads(gdt);
      _updateIceCreamMachine(gdt);
    }
    _updateTargets(gdt);
  }

  void _updateAttractMode(double dt) {
    _attractTimer -= dt;
    if (_attractTimer <= 0) {
      _attractTimer = rand(6, 10);
      _spawn(
        TargetKind.tumbleweed,
      ); // a googly-eyed tumbleweed rolls by the menu
    }
  }

  // ------------------------------------------------------------------
  // Spawning
  // ------------------------------------------------------------------

  Target _makeTarget(
    TargetKind kind,
    String asset,
    double width, {
    required Motion motion,
    int hp = 1,
  }) {
    final normal = asset;
    final worn = isFever ? (_feverAsset(kind) ?? asset) : asset;
    final img = art[worn];
    final t = Target(
      kind: kind,
      motion: motion,
      asset: worn,
      baseWidth: width,
      baseHeight: width * img.height / img.width,
      hp: hp,
    );
    t.lookAsset = normal;
    return t;
  }

  String? _feverAsset(TargetKind kind) => switch (kind) {
    TargetKind.classic => 'fever_burger',
    TargetKind.doubleBacon => 'fever_burger_alt',
    TargetKind.boss => 'fever_double',
    _ => null,
  };

  void _applyLook(Target t) {
    t.asset = isFever ? (_feverAsset(t.kind) ?? t.lookAsset) : t.lookAsset;
  }

  bool get _isBossOnScreen =>
      wavePart == WavePart.managersSpecial ||
      wavePart == WavePart.angryCustomer;

  void _updateSpawning(double dt) {
    if (wavePart == WavePart.bossWarning || wavePart == WavePart.cleared) {
      return;
    }
    spawnTimer -= dt;
    if (spawnTimer > 0) return;

    final base =
        math.max(0.48, 1.3 - elapsed * 0.009) *
        (isFever ? 0.55 : 1) *
        (supersized ? 0.5 : 1);
    spawnTimer = _isBossOnScreen ? base * 2.4 : base * rand(0.75, 1.25);
    if (targets.where((t) => !t.dead).length >= Tuning.maxTargets) return;

    if (wavePart == WavePart.angryCustomer) {
      _spawn(
        _rng.nextDouble() < 0.7 ? TargetKind.classic : TargetKind.curlyFry,
      );
      return;
    }
    if (wavePart == WavePart.managersSpecial) {
      _spawn(
        [TargetKind.salad, TargetKind.curlyFry, TargetKind.ranch][_rng.nextInt(
          3,
        )],
      );
      return;
    }
    if (isFever) {
      final p = _rng.nextDouble();
      _spawn(
        p < 0.55
            ? TargetKind.classic
            : (p < 0.85 ? TargetKind.doubleBacon : TargetKind.curlyFry),
      );
      return;
    }

    final extra = _rng.nextDouble();
    if (elapsed > 8 && extra < 0.07) return _spawn(TargetKind.tumbleweed);
    if (elapsed > 14 && extra >= 0.07 && extra < 0.12) {
      return _spawn(TargetKind.ranch);
    }
    if (elapsed > 20 && extra >= 0.12 && extra < 0.145) {
      return _spawn(TargetKind.ghostPepper);
    }

    final salad = elapsed > 6 ? 0.12 : 0.0;
    const fry = 0.08;
    final dbl = elapsed > 12 ? math.min(0.3, 0.12 + elapsed * 0.002) : 0.0;
    final roll = _rng.nextDouble();
    if (roll < salad) {
      _spawn(TargetKind.salad);
    } else if (roll < salad + fry) {
      _spawn(TargetKind.curlyFry);
    } else if (roll < salad + fry + dbl) {
      _spawn(TargetKind.doubleBacon);
    } else {
      _spawn(TargetKind.classic);
    }
  }

  void _spawn(TargetKind kind) {
    final w = size.x, h = size.y;
    final fromLeft = _rng.nextBool();
    switch (kind) {
      case TargetKind.classic:
      case TargetKind.doubleBacon:
        final isDouble = kind == TargetKind.doubleBacon;
        final asset = isDouble ? 'burger_double_bacon' : 'burger_classic';
        final width = w * (isDouble ? 0.3 : 0.25);
        if (_rng.nextBool()) {
          final t =
              _makeTarget(
                  kind,
                  asset,
                  width,
                  motion: Motion.road,
                  hp: isDouble ? 2 : 1,
                )
                ..startX = vanishX + rand(-w * 0.04, w * 0.04)
                ..endX = w / 2 + rand(-w * 0.3, w * 0.3)
                ..duration =
                    math.max(2.6, 5.2 - elapsed * 0.025) *
                    (isDouble ? 1.15 : 1) /
                    pace;
          t.x = t.startX;
          t.y = horizonY;
          t.scale = t.minScale;
          targets.add(t);
        } else {
          const gravity = 420.0;
          final t = _makeTarget(
            kind,
            asset,
            width,
            motion: Motion.lob,
            hp: isDouble ? 2 : 1,
          )..gravity = gravity;
          final x0 = fromLeft ? -width * 0.6 : w + width * 0.6;
          final y0 = h * rand(0.2, 0.45);
          final flight = math.max(2.3, 3.8 - elapsed * 0.015) / pace;
          final x1 = w * rand(0.22, 0.78);
          t
            ..x = x0
            ..y = y0
            ..vx = (x1 - x0) / flight
            ..vy = (groundY - y0 - 0.5 * gravity * flight * flight) / flight
            ..spin = rand(-1.2, 1.2)
            ..z = 12;
          targets.add(t);
        }
      case TargetKind.curlyFry:
        final width = w * 0.2;
        final t =
            _makeTarget(kind, 'golden_curly_fry', width, motion: Motion.zip)
              ..speed = w / rand(0.95, 1.3) * (fromLeft ? 1 : -1) * pace
              ..baseY = h * rand(0.22, 0.55)
              ..amplitude = 34
              ..frequency = 9
              ..z = 14;
        t
          ..x = fromLeft ? -width : w + width
          ..y = t.baseY
          ..spin = fromLeft ? 9 : -9;
        targets.add(t);
      case TargetKind.salad:
        final width = w * 0.27;
        final t =
            _makeTarget(kind, 'hazard_soggy_salad', width, motion: Motion.zip)
              ..speed = w / rand(4.5, 6) * (fromLeft ? 1 : -1)
              ..baseY = h * rand(0.28, 0.58)
              ..amplitude = 10
              ..frequency = 2
              ..z = 13;
        t
          ..x = fromLeft ? -width : w + width
          ..y = t.baseY;
        targets.add(t);
      case TargetKind.ranch:
        // Floats up the road straight at the camera lens, growing as it comes.
        final t =
            _makeTarget(
                kind,
                'hazard_ranch_packet',
                w * 0.26,
                motion: Motion.road,
              )
              ..startX = vanishX + rand(-w * 0.04, w * 0.04)
              ..endX = w * rand(0.3, 0.7)
              ..duration = math.max(3.2, 4.8 - elapsed * 0.01) / pace
              ..minScale = 0.28;
        t
          ..x = t.startX
          ..y = horizonY
          ..scale = t.minScale;
        targets.add(t);
      case TargetKind.tumbleweed:
        final width = w * 0.2;
        final t =
            _makeTarget(kind, 'hazard_tumbleweed', width, motion: Motion.zip)
              ..speed = w / rand(2.2, 3.2) * (fromLeft ? 1 : -1)
              ..baseY = groundY - (groundY - horizonY) * rand(0.3, 0.7)
              ..amplitude = 14
              ..frequency = 8
              ..z = 11;
        t
          ..x = fromLeft ? -width : w + width
          ..y = t.baseY
          ..spin = t.speed / (width / 2);
        targets.add(t);
      case TargetKind.ghostPepper:
        final width = w * 0.22;
        final t =
            _makeTarget(kind, 'powerup_ghost_pepper', width, motion: Motion.zip)
              ..speed = w / rand(1.3, 1.7) * (fromLeft ? 1 : -1)
              ..baseY = h * rand(0.2, 0.48)
              ..amplitude = 28
              ..frequency = 6
              ..z = 16
              ..tint = const Color(0xFFFF2610);
        t
          ..x = fromLeft ? -width : w + width
          ..y = t.baseY;
        targets.add(t);
      case TargetKind.boss:
        _spawnBoss();
      case TargetKind.customer:
      case TargetKind.debris:
      case TargetKind.iceCreamMachine:
      case TargetKind.unplugSwitch:
        break; // spawned by their own events
    }
  }

  // ------------------------------------------------------------------
  // Movement
  // ------------------------------------------------------------------

  void _updateTargets(double dt) {
    final w = size.x;
    for (final t in targets) {
      if (t.dead) {
        t.updateDeath(dt);
        continue;
      }
      t.age += dt;
      if (t.flash > 0) t.flash = math.max(0, t.flash - dt * 6);
      if (t.kind == TargetKind.ghostPepper) {
        t.tintAmount = 0.25 + 0.2 * math.sin(t.age * 20);
      }

      switch (t.motion) {
        case Motion.road:
          t.progress = math.min(1, t.progress + dt / t.duration);
          final p = t.progress;
          final eased = math.pow(p, 1.4).toDouble();
          final gallop = (math.sin(t.age * 14)).abs() * 5 * p;
          t.x = t.startX + (t.endX - t.startX) * p;
          t.y = horizonY + (groundY - horizonY) * eased - gallop;
          t.scale = t.minScale + (1 - t.minScale) * p;
          t.z = 2 + p * 10;
          if (p >= 1) _reachedPatty(t);
        case Motion.lob:
          t.vy += t.gravity * dt;
          t.x += t.vx * dt;
          t.y += t.vy * dt;
          t.rotation += t.spin * dt;
          if (t.vy > 0 && t.y >= groundY) _reachedPatty(t);
        case Motion.zip:
          t.x += t.speed * dt;
          t.y = t.baseY + math.sin(t.age * t.frequency) * t.amplitude;
          if (t.kind == TargetKind.salad || t.kind == TargetKind.ghostPepper) {
            t.rotation = math.sin(t.age * 2.2) * 0.08;
          } else {
            t.rotation += t.spin * dt;
          }
          final margin = t.baseWidth + 40;
          if ((t.speed > 0 && t.x > w + margin) ||
              (t.speed < 0 && t.x < -margin)) {
            t.dead = true;
            t.deathStyle = null;
          }
        case Motion.patrol:
          if (t.kind == TargetKind.salad && t.age > 12) {
            t.leaving = true; // offended salads give up
          }
          if (!t.leaving) {
            if (t.x < w * 0.22 && t.vx < 0) t.vx = t.vx.abs();
            if (t.x > w * 0.78 && t.vx > 0) t.vx = -t.vx.abs();
          }
          t.x += t.vx * dt;
          t.y = t.baseY - (math.sin(t.age * 9)).abs() * 8;
          t.rotation = math.sin(t.age * 5) * 0.07;
          if (t.leaving && (t.x > w + t.baseWidth || t.x < -t.baseWidth)) {
            t.dead = true;
            t.deathStyle = null;
          }
        case Motion.fixed:
          if (t.dropHeight > 0) {
            t.dropHeight = math.max(0, t.dropHeight - 1500 * dt);
            if (t.dropHeight == 0 && t.kind == TargetKind.iceCreamMachine) {
              _machineLanded(t);
            }
          }
          final rattle =
              (t.kind == TargetKind.iceCreamMachine && t.dropHeight == 0)
              ? math.sin(t.age * 47) * 2
              : 0.0;
          t.y = t.baseY - t.dropHeight + rattle;
      }

      // FEVER-DREAM swirl
      const steady = {
        TargetKind.ghostPepper,
        TargetKind.customer,
        TargetKind.iceCreamMachine,
        TargetKind.unplugSwitch,
      };
      if (isFever && !steady.contains(t.kind)) {
        t.swirlX = math.cos(t.age * 5.3 + t.swirlPhase) * Tuning.feverSwirl;
        t.swirlY =
            math.sin(t.age * 7.1 + t.swirlPhase) * Tuning.feverSwirl * 0.7;
      } else {
        t.swirlX *= 0.9;
        t.swirlY *= 0.9;
      }
    }
    targets.removeWhere((t) => t.finished);
  }

  void _reachedPatty(Target t) {
    if (t.dead) return;
    if (phase == GamePhase.tutorial) {
      // Tutorial burgers get a do-over instead of costing a hat.
      t.kill(DeathStyle.fade);
      if (tutorialStep == 1) _startTutorialStep(1);
      return;
    }
    switch (t.kind) {
      case TargetKind.debris:
        return _debrisHitPatty(t);
      case TargetKind.ranch:
        return _ranchOnLens(t);
      default:
        break;
    }
    t.kill();
    _splat(
      'splat_ketchup',
      Offset(t.x, groundY),
      t.kind == TargetKind.boss ? 2.2 : 1.0,
    );
    _explode(t.kind, Offset(t.x, t.y), intensity: 0.6);
    final DeathCause cause;
    if (t.kind == TargetKind.boss) {
      cause = DeathCause.boss;
      banners.add(
        GameBanner(
          'TRAMPLED.',
          font: GameText.deadpan,
          size: 40,
          duration: 1.2,
        ),
      );
      _shake(20);
    } else if (t.kind == TargetKind.doubleBacon) {
      cause = DeathCause.doubleBacon;
      _shake(12);
    } else {
      cause = DeathCause.classic;
      _shake(10);
    }
    _loseLife(cause);
  }

  // ------------------------------------------------------------------
  // Input (from the Flutter Listener in main.dart)
  // ------------------------------------------------------------------

  void pointerDown(Offset p) {
    if (_alvieRect.contains(p) && _canPetAlvie) {
      _petAlvie();
      return;
    }
    if (phase != GamePhase.playing && phase != GamePhase.tutorial) return;
    final pause = Offset(size.x - 36, _hudTop + 20);
    if ((p - pause).distance < 34) {
      if (gameOverCountdown == null) this.pause();
      return;
    }
    if (gameOverCountdown != null) return;
    if (ranchGlobs.any((g) => g.opacity > 0.15 && g.contains(p))) {
      return; // that's a scrub, not a shot
    }
    _fire(p);
  }

  /// Windshield-wiper your thumb across the ranch to clear it.
  void pointerMove(Offset p, Offset delta) {
    if (phase != GamePhase.playing && phase != GamePhase.tutorial) return;
    if (ranchGlobs.isEmpty) return;
    final distance = delta.distance;
    if (distance < 1) return;
    var scrubbed = false;
    for (final g in ranchGlobs) {
      if (g.opacity > 0.08 && g.contains(p)) {
        g.opacity -= distance / (g.size * Tuning.ranchScrubEffort);
        scrubbed = true;
        if (g.opacity <= 0.1 && !g.wiped) {
          g.wiped = true;
          data.bump(Stat.ranchWiped);
          haptics.tap();
        }
      }
    }
    if (!scrubbed) return;
    smudges.add(Smudge(p - delta, p, 26));
    _scrubSound += distance;
    if (_scrubSound > 80) {
      _scrubSound = 0;
      sound.play(Sfx.wiperScrub, volume: 0.7, rate: rand(0.85, 1.2));
    }
    if (ranchGlobs.every((g) => g.opacity <= 0.1)) {
      popups.add(
        Popup(
          'LENS CLEAN.',
          size.x / 2,
          size.y * 0.45,
          color: const Color(0xFFFFCC4D),
          size: 24,
        ),
      );
      haptics.success();
    }
  }

  // ------------------------------------------------------------------
  // Shooting
  // ------------------------------------------------------------------

  void _fire(Offset p) {
    if (realTime - lastShotTime < weapon.cooldown) return;
    lastShotTime = realTime;

    if (frozen > 0) {
      popups.add(
        Popup(
          'FROZEN.',
          muzzle.dx,
          muzzle.dy - 20,
          color: const Color(0xFFBFE6FF),
          size: 18,
        ),
      );
      haptics.tap();
      return;
    }
    if (clogged) {
      sound.play(Sfx.ketchupClog, volume: 0.8, rate: rand(0.85, 1.2));
      haptics.tap();
      final tapValue = (data.noShakeMode || !_sensorAlive)
          ? 1 / Tuning.tapsToUnclog
          : Tuning.shakeTapValue;
      _registerUnclog(tapValue, byShake: false);
      return;
    }

    sound.play(
      weapon == Weapon.goldenSpatula ? Sfx.spatulaClang : Sfx.revolver,
      volume: 0.9,
      rate: weapon.soundRate,
    );
    haptics.shot(weapon);
    shootPose = 0.16;
    final m = muzzle;
    flashes.add(
      MuzzleFlash(
        art['soft_dot'],
        m,
        size.x * 0.2 * (weapon == Weapon.ketchupCannon ? 1.6 : 1),
        isFever ? _neon() : weapon.flashColor,
      ),
    );
    tracers.add(
      Tracer(
        m,
        p,
        isFever ? _neon() : weapon.flashColor,
        weapon == Weapon.goldenSpatula
            ? 8
            : (weapon == Weapon.ketchupCannon ? 6 : 2.5),
      ),
    );
    _shake(weapon.shake);

    final hit = _targetAt(p);
    if (hit != null) {
      _hit(hit, p);
    } else {
      _missed(p);
    }

    // Clog heat meter: sustained fire builds pressure
    if (weapon.canClog || phase == GamePhase.tutorial) {
      heat += weapon.heatPerShot;
      if (heat >= 1 && phase == GamePhase.playing) _clog();
    }
  }

  Target? _targetAt(Offset p) {
    Target? best;
    var bestScore = double.infinity;
    for (final t in targets) {
      if (t.dead) continue;
      final d = (Offset(t.x + t.swirlX, t.y + t.swirlY) - p).distance;
      final r = t.radius + Tuning.touchSlop;
      if (d > r) continue;
      var s = d / r - t.z * 0.001;
      if (t.kind == TargetKind.customer ||
          t.kind == TargetKind.iceCreamMachine) {
        s += 1; // anything else wins
      }
      if (s < bestScore) {
        bestScore = s;
        best = t;
      }
    }
    return best;
  }

  void _hit(Target t, Offset p) {
    switch (t.kind) {
      case TargetKind.salad:
        _shotSalad(t);
      case TargetKind.boss:
        _damageBoss(t, p);
      case TargetKind.doubleBacon when !t.cracked:
        _crack(t, p);
      case TargetKind.ranch:
        if (t.progress < Tuning.ranchSafeProgress) {
          _destroy(t, p, label: 'RANCH AVERTED.');
        } else {
          _ranchOnLens(t);
        }
      case TargetKind.customer:
        _shotCustomer(t);
      case TargetKind.debris:
        if (t.lookAsset == 'thrown_ice_cream') {
          t.kill(DeathStyle.wilt); // frozen glob slides down...
          _freezeWeapon('BRAIN FREEZE.');
        } else {
          _swatDebris(t, p);
        }
      case TargetKind.iceCreamMachine:
        // Missed the lever, hit the ice cream.
        _freezeWeapon('YOU HIT THE ICE CREAM.');
      case TargetKind.unplugSwitch:
        _tapUnplug(t);
      case TargetKind.classic:
      case TargetKind.doubleBacon:
      case TargetKind.curlyFry:
      case TargetKind.tumbleweed:
      case TargetKind.ghostPepper:
        _destroy(t, p);
    }
  }

  void _missed(Offset p) {
    if (streak >= 3) {
      popups.add(
        Popup(
          'STREAK LOST',
          p.dx,
          p.dy - 20,
          color: const Color(0xCCFFFFFF),
          size: 15,
        ),
      );
    }
    streak = 0;
    _spray(
      'soft_dot',
      p,
      6,
      size.x * 0.05,
      60,
      170,
      tint: const Color(0xFFD9B380),
    );
  }

  void _crack(Target t, Offset p) {
    t.cracked = true;
    t.hp -= 1;
    t.tint = const Color(0xFFFF8C33);
    t.tintAmount = 0.3;
    t.progress = math.max(0, t.progress - weapon.knockback);
    if (t.motion == Motion.lob) t.vy -= weapon.knockback * 3000;
    _spray('flying_cheese', p, 5, size.x * 0.06, 220, 520);
    _weaponSplat(p, 0.6);
    popups.add(
      Popup('CRACKED', t.x, t.y - 30, color: const Color(0xFFFFCC4D), size: 18),
    );
    sound.play(Sfx.burgerSplat, volume: 0.6, rate: 1.2);
    haptics.splat();
  }

  void _destroy(Target t, Offset p, {String? label}) {
    final reward = t.kind.reward;
    final points = reward.$1 * multiplier;
    _addScore(points, reward.$2, Offset(t.x, t.y));
    _record(t.kind, points);
    if (t.kind == TargetKind.classic || t.kind == TargetKind.doubleBacon) {
      data.bump(Stat.burgersBlasted);
    }
    streak += 1;
    _explode(t.kind, Offset(t.x, t.y));
    _weaponSplat(p, 1);
    sound.play(Sfx.burgerSplat, volume: 0.9, rate: rand(0.92, 1.08));
    haptics.splat();
    if (label != null) {
      popups.add(
        Popup(label, t.x, t.y - 34, color: const Color(0xFFFFCC4D), size: 15),
      );
    }
    if (weapon == Weapon.goldenSpatula) {
      popups.add(
        Popup(
          'CLANG!',
          p.dx,
          p.dy - 40,
          color: const Color(0xFFE0E6F5),
          size: 28,
        ),
      );
      t.flingDir = p.dx < size.x / 2 ? -1 : 1;
      t.kill(DeathStyle.fling);
    } else {
      t.kill();
    }
    if (t.kind == TargetKind.ghostPepper) {
      _startFever();
    } else {
      _checkHighNoon();
    }
  }

  void _shotSalad(Target t) {
    if (phase == GamePhase.tutorial) {
      t.kill(DeathStyle.wilt);
      banners.add(
        GameBanner(
          "We don't do that here.",
          font: GameText.deadpan,
          size: 28,
          duration: 1.4,
        ),
      );
      sound.play(Sfx.saladFail);
      haptics.warning();
      _tutorialTarget = null;
      _tutorialTimer = -1.2;
      tutorialStep = 2;
      Future<void>.delayed(const Duration(milliseconds: 1300), () {
        if (phase == GamePhase.tutorial &&
            tutorialStep == 2 &&
            _tutorialTarget == null) {
          _startTutorialStep(2);
        }
      });
      return;
    }
    t.kill(DeathStyle.wilt);
    shotASalad = true;
    saladsShot += 1;
    data.bump(Stat.saladsShot);
    if (data.stat(Stat.saladsShot) >= Tuning.lettuceWigSalads) {
      _unlockHat(Hat.lettuceWig);
    }
    streak = 0;
    highNoonRemaining = 0;
    sound.play(Sfx.saladFail);
    haptics.warning();
    vignette = 1;
    banners.add(
      GameBanner(
        'REALLY? A SALAD?',
        font: GameText.deadpan,
        size: 32,
        duration: 1.6,
      ),
    );
    _spray(
      'flying_lettuce',
      Offset(t.x, t.y),
      6,
      size.x * 0.08,
      120,
      320,
      tint: const Color(0xFF808C52),
    );
    _loseLife(DeathCause.salad, quiet: true);
  }

  void _weaponSplat(Offset p, double scale) {
    if (isFever) {
      for (final c in _neonColors) {
        _spray('soft_dot', p, 3, size.x * 0.035, 250, 800, tint: c);
      }
      for (var i = 0; i < 3; i++) {
        _splat(
          _rng.nextBool() ? 'splat_ketchup' : 'splat_mustard',
          p + Offset(rand(-50, 50), rand(-50, 50)),
          0.7 * scale,
          tint: _neon(),
          additive: true,
        );
      }
      return;
    }
    if (weapon == Weapon.goldenSpatula) {
      _spray(
        'soft_dot',
        p,
        8,
        size.x * 0.03,
        300,
        700,
        tint: const Color(0xFFE0E6F5),
      );
      return;
    }
    final asset = weapon.splat == SplatStyle.mustard
        ? 'splat_mustard'
        : 'splat_ketchup';
    _splat(asset, p, weapon.splatScale * scale);
    for (var i = 0; i < weapon.extraSplats; i++) {
      final spread = 46 * weapon.splatScale;
      _splat(
        asset,
        p + Offset(rand(-spread, spread), rand(-spread, spread)),
        weapon.splatScale * scale * 0.55,
      );
    }
  }

  void _addScore(int points, int gold, Offset at) {
    score += points;
    _goldAccum +=
        gold *
        (supersized ? Tuning.supersizeGold : 1) *
        (nightShift ? 2 : 1) *
        (lowBatteryOutlaw ? Tuning.lowBatteryGold : 1);
    goldEarned = _goldAccum.floor();
    final m = multiplier;
    popups.add(
      Popup(
        m > 1 ? '+$points x$m' : '+$points',
        at.dx,
        at.dy,
        color: isFever
            ? _neon()
            : (isHighNoon ? const Color(0xFFFFCC4D) : const Color(0xFFFFFFFF)),
        size: isFever ? 32 : 26,
      ),
    );
  }

  void _record(TargetKind kind, int points) {
    kills[kind] = (kills[kind] ?? 0) + 1;
    earnedBy[kind] = (earnedBy[kind] ?? 0) + points;
  }

  // ------------------------------------------------------------------
  // Lives & game over
  // ------------------------------------------------------------------

  void _loseLife(DeathCause cause, {bool quiet = false}) {
    if (lives <= 0 || gameOverCountdown != null) return;
    lives -= 1;
    lastDeathCause = cause;
    streak = 0;
    if (!quiet) {
      vignette = math.max(vignette, 0.7);
      haptics.warning();
    }
    _shake(12);
    if (lives <= 0) _triggerGameOver();
  }

  void _triggerGameOver() {
    gameOverCountdown = 1.8;
    highNoonRemaining = 0;
    if (isFever) _endFever();
    _stopShakeSensor();
    clogged = false;
    _letterboxWanted = true;
    for (final t in targets) {
      if (!t.dead) t.kill(DeathStyle.fade);
    }
    banners.add(
      GameBanner('THE END.', font: GameText.deadpan, size: 44, duration: 1.4),
    );
  }

  void _finishGameOver() {
    gameOverCountdown = null;
    phase = GamePhase.gameOver;
    _letterboxWanted = false;
    if (!shotASalad && score >= Tuning.noSaladsBadgeScore) {
      _earn(Badge.noSaladsAllowed, announce: false);
    }
    final isNew = data.recordRun(score: score, gold: goldEarned);
    lastRun = RunSummary(
      score: score,
      gold: goldEarned,
      highScore: data.highScore,
      isNewHighScore: isNew,
      epitaph: _epitaph(),
      lines: _receiptLines(),
      newBadges: List.of(badgesThisRun),
      wave: wave,
      review: _review(),
      reviewer: const [
        'disgruntled_patron78',
        'ranchlover_1987',
        'NoPicklesPlease',
        'AlvieFanClub',
        'hungry_in_tucson',
        'TrueCowboy99',
      ][_rng.nextInt(6)],
    );
    sound.play(Sfx.receiptPrint);
    overlays.add(ovReceipt);
    final runs = data.completeRun();
    if (runs >= Tuning.ratePromptAfterRuns && !data.ratePromptDone) {
      _ratePromptIn = 2.6;
    }
  }

  String _epitaph() {
    final now = DateTime.now();
    final hour = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final time =
        '$hour:${now.minute.toString().padLeft(2, '0')} ${now.hour < 12 ? 'AM' : 'PM'}';
    final specific = switch (lastDeathCause) {
      DeathCause.doubleBacon => [
        'Trampled by a Double Bacon Melt at $time.',
        'Two patties. Zero mercy.',
      ],
      DeathCause.classic => [
        'Outdrawn by a sesame seed bun.',
        'Flattened by a perfectly ordinary cheeseburger at $time.',
      ],
      DeathCause.boss => [
        "The Manager's Special was, in fact, very special.",
        'Trampled by a Triple-Decker at $time. No refunds.',
      ],
      DeathCause.salad => [
        'She died doing what she loved: refusing to eat a side salad.',
        'Shot a salad. The desert does not forgive.',
      ],
      DeathCause.customer => [
        'Asked to speak to the manager. The manager was Death.',
        'Killed by a strongly worded receipt at $time.',
      ],
      DeathCause.unknown => <String>[],
    };
    const generic = [
      'Outdrawn by a sesame seed bun.',
      'Too much cheddar. Not enough grit.',
      'The drive-thru claimed another soul.',
      'Hold the pickles. Hold the funeral.',
      'Survived by her horse, who is a vegetarian.',
    ];
    if (specific.isNotEmpty && _rng.nextDouble() < 0.6) {
      return specific[_rng.nextInt(specific.length)];
    }
    return generic[_rng.nextInt(generic.length)];
  }

  /// A fake 1-star drive-thru review, based on how the run ended.
  String _review() {
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    final day = days[DateTime.now().weekday - 1];
    final options = switch (lastDeathCause) {
      DeathCause.salad => [
        'Shot a Caesar salad by mistake. Ruined my whole $day.',
        'Shot a Caesar salad. Ruined my whole week.',
        'The salad was the only healthy thing here and I shot it.',
      ],
      DeathCause.boss => [
        'Flattened by a Triple-Decker. Service was too fast.',
        "Ordered the Manager's Special. It ordered me.",
      ],
      DeathCause.doubleBacon => [
        'Two patties, zero respect. Would not get trampled again.',
        'Double Bacon Melt ran me over. Bacon was crispy though.',
      ],
      DeathCause.classic => [
        'A regular cheeseburger ran me over. Not even a combo.',
        'Outdrawn by a sesame seed bun. Embarrassing.',
      ],
      DeathCause.customer => [
        'Another customer complained harder than me. Unacceptable.',
        'Got hit with a receipt. Emotionally.',
      ],
      DeathCause.unknown => [
        'The drive-thru claimed my soul. Fries were cold.',
      ],
    };
    return '★☆☆☆☆ — ${options[_rng.nextInt(options.length)]}';
  }

  List<ReceiptLine> _receiptLines() {
    const menu = [
      (TargetKind.classic, 'Classic Burger'),
      (TargetKind.doubleBacon, 'Double Bacon Melt'),
      (TargetKind.curlyFry, 'Curly Fries'),
      (TargetKind.boss, "Manager's Special"),
      (TargetKind.tumbleweed, 'Feral Tumbleweed'),
      (TargetKind.ghostPepper, 'Ghost Pepper'),
      (TargetKind.debris, 'Thrown Item Returned'),
      (TargetKind.ranch, 'Ranch Averted'),
      (TargetKind.unplugSwitch, 'Ice Cream Machine Unplugged'),
      (TargetKind.customer, 'Angry Customer Survived'),
    ];
    final lines = <ReceiptLine>[];
    for (final (kind, name) in menu) {
      final n = kills[kind] ?? 0;
      if (n > 0) {
        lines.add(ReceiptLine('${n}x $name', '\$${earnedBy[kind] ?? 0}'));
      }
    }
    if ((kills[TargetKind.boss] ?? 0) == 0 &&
        (earnedBy[TargetKind.boss] ?? 0) > 0) {
      lines.add(
        ReceiptLine(
          '1x Triple-Decker (Escaped)',
          '\${earnedBy[TargetKind.boss]}',
        ),
      );
    }
    if (ranchOnLens > 0) {
      lines.add(ReceiptLine('${ranchOnLens}x Lens Cleaning Fee', '\$4.99'));
    }
    if (unclogs > 0) {
      lines.add(ReceiptLine('${unclogs}x Bottle Shake', '\$0.00'));
    }
    if (freezes > 0) {
      lines.add(ReceiptLine('${freezes}x Brain Freeze', 'ON US'));
    }
    if (customerCalmed) {
      lines.add(const ReceiptLine('1x Karen Compliment', 'PRICELESS'));
    }
    if (customersShot > 0) {
      lines.add(
        ReceiptLine(
          '${customersShot}x Customer Shot',
          '-\$${customersShot * Tuning.customerPenalty}',
        ),
      );
    }
    if (complaintsTotal > 0) {
      lines.add(ReceiptLine('${complaintsTotal}x Complaint Filed', 'NOTED'));
    }
    const jokes = [
      ReceiptLine('1x Extra Napkins', '\$0.00'),
      ReceiptLine('1x Lost Hat', 'SENTIMENTAL'),
      ReceiptLine('1x Alvie Tip Jar', '\$1.00'),
      ReceiptLine('1x Existential Dread', 'REFILL'),
    ];
    lines.add(jokes[_rng.nextInt(jokes.length)]);
    if (saladsShot > 0) {
      lines.add(
        ReceiptLine(
          '${saladsShot}x Side Salad Shot',
          lastDeathCause == DeathCause.salad ? 'FATAL' : '-$saladsShot HAT',
          fatal: lastDeathCause == DeathCause.salad,
        ),
      );
    }
    switch (lastDeathCause) {
      case DeathCause.classic:
        lines.add(
          const ReceiptLine('1x Trampled By Burger', 'FATAL', fatal: true),
        );
      case DeathCause.doubleBacon:
        lines.add(
          const ReceiptLine('1x Trampled By Bacon', 'FATAL', fatal: true),
        );
      case DeathCause.boss:
        lines.add(
          const ReceiptLine('1x Triple-Decker Trample', 'FATAL', fatal: true),
        );
      case DeathCause.customer:
        lines.add(
          const ReceiptLine('1x Death By Complaint', 'FATAL', fatal: true),
        );
      case DeathCause.salad:
      case DeathCause.unknown:
        break;
    }
    return lines;
  }

  // ------------------------------------------------------------------
  // HIGH NOON & FEVER-DREAM
  // ------------------------------------------------------------------

  void _checkHighNoon() {
    if (isHighNoon ||
        isFever ||
        streak < Tuning.highNoonStreak ||
        gameOverCountdown != null) {
      return;
    }
    streak = 0;
    highNoonRemaining = Tuning.highNoonDuration;
    sound.play(Sfx.highNoonWhistle);
    haptics.success();
    banners.add(
      GameBanner(
        'HIGH NOON',
        subtitle: '2X POINTS',
        color: const Color(0xFFFFCC4D),
        size: 52,
        duration: 1.6,
      ),
    );
  }

  void _startFever() {
    if (gameOverCountdown != null) return;
    final wasFever = isFever;
    feverRemaining = Tuning.feverDuration;
    highNoonRemaining = 0;
    streak = 0;
    if (!wasFever) {
      _livesAtFeverStart = lives;
      for (final t in targets) {
        _applyLook(t);
      }
      sound.setFever(true);
      sound.play(_rng.nextBool() ? Sfx.pattyYeehaw : Sfx.pattyEatMustard);
      popups.add(
        Popup(
          _rng.nextBool() ? 'YEE-HAW!' : 'EAT MUSTARD, YOU PATTY!',
          size.x / 2,
          _pattyFeet - _pattyHeight - 20,
          color: const Color(0xFFFFE01A),
          size: 22,
        ),
      );
    }
    haptics.bossHit();
    _shake(26);
    vignette = 0.5;
    banners.add(
      GameBanner(
        'FEVER-DREAM TIME!',
        subtitle: 'x${Tuning.feverMultiplier}!!',
        color: const Color(0xFFFFCC4D),
        size: 38,
        duration: 1.8,
      ),
    );
  }

  void _endFever() {
    feverRemaining = 0;
    sound.setFever(false);
    for (final t in targets) {
      _applyLook(t);
    }
  }

  // ------------------------------------------------------------------
  // Boss wave 1: The Manager's Special
  // ------------------------------------------------------------------

  void _announceBoss() {
    banners.add(
      GameBanner(
        wave == finalWave
            ? 'THE FINAL ORDER\nAPPROACHES.'
            : "THE MANAGER'S SPECIAL\nAPPROACHES.",
        subtitle: '${Tuning.bossHp} TAPS. NO SUBSTITUTIONS.',
        size: 26,
        duration: Tuning.bossWarning,
        blink: true,
        band: const Color(0xFF8C0A08),
      ),
    );
    sound.play(Sfx.siren);
    haptics.warning();
    vignette = 0.6;
  }

  void _spawnBoss() {
    final w = size.x;
    final width = math.min(w * 0.8, 420.0);
    final t =
        _makeTarget(
            TargetKind.boss,
            'boss_triple_decker',
            width,
            motion: Motion.road,
            hp: Tuning.bossHp,
          )
          ..startX = vanishX
          ..endX = w / 2
          ..duration = math.max(6.5, 10.5 - (wave ~/ 2) * 0.8) / pace
          ..minScale = 0.42;
    t
      ..x = vanishX
      ..y = horizonY
      ..scale = t.minScale;
    targets.add(t);
    boss = t;
    _shake(8);
  }

  void _damageBoss(Target t, Offset p) {
    t.hp -= 1;
    score += 5 * multiplier;
    earnedBy[TargetKind.boss] =
        (earnedBy[TargetKind.boss] ?? 0) +
        5 * multiplier; // counted on the boss line
    t.flash = 1;
    t.progress = math.max(0, t.progress - weapon.knockback * 0.35);
    _spray('flying_cheese', p, 2, size.x * 0.06, 250, 550);
    _spray('flying_lettuce', p, 1, size.x * 0.08, 250, 550);
    _weaponSplat(p, 0.5);
    sound.play(Sfx.burgerSplat, volume: 0.7, rate: rand(0.85, 1.1));
    haptics.bossHit();
    _shake(weapon.shake + 3);
    if (t.hp > 0) return;

    final reward = TargetKind.boss.reward;
    final points = reward.$1 * multiplier;
    _addScore(points, reward.$2, Offset(t.x, t.y));
    _record(TargetKind.boss, points);
    data.bump(Stat.burgersBlasted);
    streak += 3;
    _explode(TargetKind.boss, Offset(t.x, t.y));
    for (var i = 0; i < 3; i++) {
      _splat(
        i.isEven ? 'splat_ketchup' : 'splat_mustard',
        Offset(t.x + rand(-60, 60), t.y + rand(-60, 60)),
        1.6,
      );
    }
    t.kill();
    banners.add(
      GameBanner(
        'ORDER UP.',
        subtitle: '+$points  ·  +${reward.$2} GREASY GOLD',
        font: GameText.deadpan,
        color: const Color(0xFFFFCC4D),
        duration: 1.4,
      ),
    );
    _earn(Badge.burgerBrawler);
    haptics.success();
    _shake(22);
    _checkHighNoon();
  }

  // ------------------------------------------------------------------
  // Boss wave 2: The Angry Customer
  // ------------------------------------------------------------------

  void _announceCustomer() {
    banners.add(
      GameBanner(
        'SHE WANTS TO SPEAK\nTO THE MANAGER.',
        subtitle: "SHOOT WHAT SHE THROWS. NOT HER.",
        size: 26,
        duration: Tuning.bossWarning,
        blink: true,
        band: const Color(0xFF8C0A08),
      ),
    );
    sound.play(Sfx.siren);
    haptics.warning();
    vignette = 0.6;
  }

  void _spawnCustomer() {
    final w = size.x;
    final t =
        _makeTarget(
            TargetKind.customer,
            'boss_angry_customer',
            math.min(w * 0.42, 230),
            motion: Motion.patrol,
          )
          ..baseY = size.y * 0.38
          ..vx = -w * 0.24
          ..z = 18;
    t
      ..x = w + t.baseWidth * 0.6
      ..y = t.baseY;
    targets.add(t);
    customer = t;
    customerThrowTotal = Tuning.customerThrows;
    customerThrowsLeft = Tuning.customerThrows;
    customerShotDown = 0;
    customerThrowTimer = 1;
    customerLeaving = false;
    complaintsThisWave = 0;
    sound.play(Sfx.karenManager);
    popups.add(
      Popup(
        'I WANT TO SPEAK TO THE FRONTIER MANAGER!',
        w / 2,
        t.baseY - t.baseHeight * 0.6,
        size: 14,
        font: GameText.deadpan,
      ),
    );
  }

  void _updateCustomer(double dt) {
    final c = customer;
    if (c == null || c.dead) {
      _finishCustomerWave();
      return;
    }
    if (customerLeaving) return;
    customerThrowTimer -= dt;
    if (customerThrowTimer <= 0 && customerThrowsLeft > 0) {
      _customerThrows(c);
      customerThrowsLeft -= 1;
      customerThrowTimer = rand(0.75, 1.2);
    }
    final inFlight = targets.any((t) => t.kind == TargetKind.debris && !t.dead);
    if (customerThrowsLeft <= 0 && !inFlight) {
      customerLeaving = true;
      c
        ..leaving = true
        ..vx = size.x * 0.6;
      banners.add(
        GameBanner(
          'SHE LEFT A 1-STAR REVIEW.',
          font: GameText.deadpan,
          size: 26,
          duration: 1.6,
        ),
      );
    }
  }

  void _customerThrows(Target c) {
    final w = size.x;
    final hand = Offset(c.x - c.baseWidth * 0.3, c.y - c.baseHeight * 0.15);
    final roll = _rng.nextDouble();
    if (roll < 0.25) {
      for (var i = 0; i < 3; i++) {
        _lobDebris('thrown_fries', w * 0.1, hand, slow: 1 + i * 0.08);
      }
    } else if (roll < 0.5) {
      _lobDebris('hazard_soggy_salad', w * 0.2, hand);
    } else if (roll < 0.7) {
      _lobDebris('thrown_receipt', w * 0.18, hand);
    } else if (roll < 0.85) {
      _lobDebris('thrown_bag', w * 0.13, hand);
    } else {
      _lobDebris('thrown_ranch_cup', w * 0.13, hand);
    }
    if (_rng.nextDouble() < 0.4) {
      const lines = [
        'THIS IS UNACCEPTABLE!',
        'MANAGER!',
        'I HAVE A COUPON.',
        "I'M A REGULAR.",
        'RUINED.',
      ];
      popups.add(
        Popup(
          lines[_rng.nextInt(lines.length)],
          c.x,
          c.y - c.baseHeight * 0.55,
          size: 15,
          font: GameText.deadpan,
        ),
      );
      if (_rng.nextDouble() < 0.4) sound.play(Sfx.karenUnacceptable);
    }
  }

  void _lobDebris(String asset, double width, Offset from, {double slow = 1}) {
    const gravity = 520.0;
    final t = _makeTarget(TargetKind.debris, asset, width, motion: Motion.lob)
      ..gravity = gravity
      ..spin = rand(-6, 6)
      ..z = 20;
    final flight = rand(1.5, 2.0) * slow;
    final landX = size.x / 2 + rand(-size.x * 0.12, size.x * 0.12);
    t
      ..x = from.dx
      ..y = from.dy
      ..vx = (landX - from.dx) / flight
      ..vy = (groundY - from.dy - 0.5 * gravity * flight * flight) / flight;
    targets.add(t);
  }

  void _swatDebris(Target t, Offset p) {
    final points = TargetKind.debris.reward.$1 * multiplier;
    _addScore(points, 0, Offset(t.x, t.y));
    _record(TargetKind.debris, points);
    if (wavePart == WavePart.angryCustomer) customerShotDown += 1;
    streak += 1;
    _explode(TargetKind.debris, Offset(t.x, t.y));
    _weaponSplat(p, 0.6);
    final line = t.lookAsset == 'hazard_soggy_salad'
        ? 'SALAD EXCEPTION.'
        : const [
            'DENIED.',
            'NO REFUNDS.',
            'RETURN TO SENDER.',
            'NOT TODAY.',
          ][_rng.nextInt(4)];
    popups.add(
      Popup(line, t.x, t.y - 30, color: const Color(0xFFFFCC4D), size: 15),
    );
    sound.play(Sfx.burgerSplat, volume: 0.6, rate: 1.3);
    haptics.splat();
    t.kill();
    _checkHighNoon();
  }

  void _debrisHitPatty(Target t) {
    t.kill(DeathStyle.fade);
    _explode(TargetKind.debris, Offset(t.x, t.y), intensity: 0.6);
    if (t.lookAsset == 'thrown_ice_cream') {
      _freezeWeapon('BRAIN FREEZE.');
      return;
    }
    if (t.lookAsset == 'thrown_bolt') {
      popups.add(Popup('BONK.', size.x / 2, groundY - 60, size: 18));
      streak = 0;
      _shake(6);
      return;
    }
    complaints += 1;
    complaintsThisWave += 1;
    complaintsTotal += 1;
    streak = 0;
    popups.add(Popup('COMPLAINT FILED.', size.x / 2, groundY - 60, size: 16));
    vignette = math.max(vignette, 0.35);
    haptics.splat();
    _shake(6);
    if (complaints >= Tuning.complaintsPerHat) {
      complaints = 0;
      _loseLife(DeathCause.customer);
    }
  }

  void _shotCustomer(Target t) {
    score = math.max(0, score - Tuning.customerPenalty);
    customersShot += 1;
    streak = 0;
    customerThrowsLeft += 3;
    customerThrowTotal += 3;
    customerThrowTimer = 0.2;
    t.flash = 1;
    banners.add(
      GameBanner(
        "SHE'S A CUSTOMER.",
        subtitle: "-${Tuning.customerPenalty}. SHE'S CALLING CORPORATE.",
        font: GameText.deadpan,
        size: 30,
        duration: 1.4,
      ),
    );
    sound.play(Sfx.karenUnacceptable);
    haptics.warning();
    vignette = 0.8;
  }

  void _finishCustomerWave() {
    customer = null;
    final calm = customerThrowTotal == 0
        ? 0.0
        : customerShotDown / customerThrowTotal;
    final gold =
        Tuning.customerBaseGold + (Tuning.customerCalmBonusGold * calm).round();
    _addScore(300 * multiplier, gold, Offset(size.x / 2, size.y * 0.5));
    _record(TargetKind.customer, 300 * multiplier); // so the receipt adds up
    final flawless = complaintsThisWave == 0;
    customerCalmed = customerCalmed || calm >= 0.5;
    banners.add(
      GameBanner(
        flawless
            ? 'CALMED DOWN. FLAWLESS SERVICE.'
            : 'SHE CALMED DOWN. MOSTLY.',
        subtitle: '+$gold GREASY GOLD',
        font: GameText.deadpan,
        size: 26,
        color: const Color(0xFFFFCC4D),
        duration: 1.6,
      ),
    );
    if (flawless) _earn(Badge.managersBadge);
    haptics.success();
    _waveCleared();
  }

  /// 0..1 "Calmed Down" meter for the HUD.
  double get calmMeter => customerThrowTotal == 0
      ? 0
      : (customerShotDown / customerThrowTotal).clamp(0.0, 1.0);

  // ------------------------------------------------------------------
  // Ranch on the lens
  // ------------------------------------------------------------------

  void _ranchOnLens(Target t) {
    t.kill(DeathStyle.pop);
    streak = 0;
    ranchOnLens += 1;
    highNoonRemaining = 0;
    sound.play(Sfx.burgerSplat, rate: 0.55);
    haptics.bossHit();
    _shake(14);
    banners.add(
      GameBanner(
        'RANCH ON THE LENS!',
        subtitle: 'SCRUB IT OFF WITH YOUR THUMB!',
        size: 30,
        duration: 1.6,
        yFraction: 0.18,
      ),
    );
    // 2-3 big, messy splats on one side, so you can still see where you're wiping.
    final count = 2 + _rng.nextInt(2);
    final left = _rng.nextBool();
    for (var i = 0; i < count; i++) {
      final x = left ? size.x * rand(0.12, 0.45) : size.x * rand(0.55, 0.88);
      ranchGlobs.add(
        RanchGlob(x, size.y * rand(0.3, 0.75), size.x * rand(0.5, 0.7)),
      );
    }
  }

  // ------------------------------------------------------------------
  // Clog heat meter + shake to unclog
  // ------------------------------------------------------------------

  void _updateHeat(double dt) {
    if (clogged) {
      _sputterTimer -= dt;
      if (_sputterTimer <= 0) {
        _sputterTimer = 0.25;
        // A few useless drops of sauce
        _spray(
          'soft_dot',
          muzzle,
          2,
          size.x * 0.025,
          40,
          140,
          tint: weapon == Weapon.mustardRepeater
              ? const Color(0xFFFFCC1A)
              : const Color(0xFFD9261A),
        );
      }
      if (!_sensorAlive &&
          realTime - _clogStartedAt > 1.5 &&
          tutorialText == null) {
        // No accelerometer data (simulator / web / no sensor): taps count fully.
      }
      return;
    }
    if (realTime - lastShotTime > Tuning.heatCoolDelay && heat > 0) {
      heat = math.max(0, heat - Tuning.heatCoolPerSecond * dt);
    }
  }

  void _clog() {
    if (clogged) return;
    clogged = true;
    heat = 1;
    unclogProgress = 0;
    _clogStartedAt = realTime;
    _unclogByShake = false;
    sound.play(Sfx.ketchupClog, rate: 0.8);
    haptics.warning();
    popups.add(Popup('pffft.', muzzle.dx, muzzle.dy, size: 18));
    if (!data.noShakeMode) _startShakeSensor();
  }

  void _startShakeSensor() {
    _accel?.cancel();
    _sensorAlive = false;
    try {
      _accel =
          userAccelerometerEventStream(
            samplingPeriod: SensorInterval.gameInterval,
          ).listen(
            (e) {
              _sensorAlive = true;
              final magnitude = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
              if (magnitude > Tuning.shakeThreshold &&
                  realTime - _lastShake > 0.15) {
                _lastShake = realTime;
                if (phase == GamePhase.playing || phase == GamePhase.tutorial) {
                  _registerUnclog(1 / Tuning.shakesToUnclog, byShake: true);
                }
              }
            },
            onError: (Object _) => _sensorAlive = false,
            cancelOnError: true,
          );
    } catch (_) {
      _sensorAlive = false;
    }
  }

  void _stopShakeSensor() {
    _accel?.cancel();
    _accel = null;
  }

  void _registerUnclog(double amount, {required bool byShake}) {
    if (!clogged) return;
    unclogProgress += amount;
    if (byShake) {
      _unclogByShake = true;
      data.bump(Stat.bottlesShaken);
      sound.play(Sfx.bottleShake, rate: rand(0.8, 1.3));
      haptics.wetThud();
      _shake(5);
    }
    _spray(
      'soft_dot',
      muzzle,
      byShake ? 5 : 2,
      size.x * 0.03,
      120,
      360,
      tint: weapon == Weapon.mustardRepeater
          ? const Color(0xFFFFCC1A)
          : const Color(0xFFD9261A),
    );
    if (unclogProgress >= 0.999) _unclog();
  }

  void _unclog() {
    clogged = false;
    heat = 0;
    unclogs += 1;
    _stopShakeSensor();
    // Cartoonish "Splat-Reload" flash: condiment everywhere.
    final asset = weapon == Weapon.mustardRepeater
        ? 'splat_mustard'
        : 'splat_ketchup';
    for (var i = 0; i < 6; i++) {
      _splat(
        asset,
        Offset(size.x * rand(0.1, 0.9), size.y * rand(0.15, 0.75)),
        rand(1.0, 1.8),
      );
    }
    sound.play(Sfx.splatReload);
    haptics.bossHit();
    _shake(16);
    banners.add(
      GameBanner(
        'SPLAT-RELOAD!',
        color: const Color(0xFFFFCC4D),
        size: 40,
        duration: 0.9,
        yFraction: 0.58,
      ),
    );
    if (_unclogByShake) _earn(Badge.certifiedKetchupShaker);
    if (phase == GamePhase.tutorial && tutorialStep == 3) _finishTutorial();
  }

  // ------------------------------------------------------------------
  // CRITICAL ERROR: ICE CREAM MACHINE BROKEN
  // ------------------------------------------------------------------

  void _startIceCreamMachine() {
    final w = size.x;
    banners.add(
      GameBanner(
        'CRITICAL ERROR:\nICE CREAM MACHINE BROKEN',
        subtitle: 'TAP THE RED UNPLUG SWITCH 5 TIMES!',
        size: 24,
        duration: 2.2,
        blink: true,
        band: const Color(0xFF8C0A08),
      ),
    );
    sound.play(Sfx.siren);
    haptics.warning();
    final width = math.min(w * 0.36, 190.0);
    final baseY = groundY - (groundY - horizonY) * 0.62;
    final x = w * rand(0.3, 0.62);
    final body =
        _makeTarget(
            TargetKind.iceCreamMachine,
            'event_ice_cream_machine',
            width,
            motion: Motion.fixed,
          )
          ..baseY = baseY
          ..dropHeight = size.y
          ..z = 16;
    body
      ..x = x
      ..y = baseY - body.dropHeight;
    targets.add(body);
    machine = body;
    final plug =
        _makeTarget(
            TargetKind.unplugSwitch,
            'unplug_switch',
            width * 0.42,
            motion: Motion.fixed,
          )
          ..baseY = baseY - body.baseHeight * 0.05
          ..dropHeight = size.y
          ..z = 17;
    plug
      ..x = x + width * 0.52
      ..y = plug.baseY - plug.dropHeight;
    targets.add(plug);
    machineSwitch = plug;
    machineLife = 0;
    machineSprayTimer = 0.8;
  }

  void _machineLanded(Target m) {
    _shake(18);
    haptics.bossHit();
    sound.play(Sfx.spatulaClang, rate: 0.6);
    _spray(
      'soft_dot',
      Offset(m.x, m.y + m.baseHeight * 0.45),
      10,
      size.x * 0.06,
      60,
      220,
      tint: const Color(0xFFD9B380),
    );
  }

  void _updateIceCreamMachine(double dt) {
    final m = machine;
    if (m == null) return;
    if (m.dead) {
      machine = null;
      return;
    }
    if (m.dropHeight > 0) return;
    machineLife += dt;
    machineSprayTimer -= dt;
    machineSmokeTimer -= dt;
    if (machineSprayTimer <= 0) {
      machineSprayTimer = rand(0.4, 0.65);
      final nozzle = Offset(m.x, m.y + m.baseHeight * 0.1);
      if (_rng.nextDouble() < 0.65) {
        _lobDebris('thrown_ice_cream', size.x * 0.13, nozzle);
      } else {
        _lobDebris('thrown_bolt', size.x * 0.07, nozzle);
      }
    }
    if (machineSmokeTimer <= 0) {
      machineSmokeTimer = 0.12;
      final top = Offset(m.x + rand(-20, 20), m.y - m.baseHeight * 0.45);
      _spray(
        'soft_dot',
        top,
        2,
        size.x * 0.09,
        40,
        90,
        tint: const Color(0xFF404040),
      );
      if (_rng.nextBool()) {
        _spray(
          'soft_dot',
          top,
          3,
          size.x * 0.02,
          150,
          420,
          tint: const Color(0xFFFFCC4D),
        );
      }
    }
    if (machineLife >= Tuning.machineMaxLife) {
      m.kill(DeathStyle.pop);
      machineSwitch?.kill(DeathStyle.fade);
      _explode(TargetKind.iceCreamMachine, Offset(m.x, m.y));
      banners.add(
        GameBanner(
          'THE MACHINE GAVE UP.',
          subtitle: 'NO SOFT SERVE TODAY.',
          font: GameText.deadpan,
          size: 30,
          duration: 1.4,
        ),
      );
      _shake(16);
      machine = null;
    }
  }

  void _tapUnplug(Target plug) {
    plug.tapsTaken += 1;
    plug.flash = 1;
    haptics.tap();
    sound.play(Sfx.spatulaClang, volume: 0.5, rate: 1.5);
    if (plug.tapsTaken < Tuning.unplugTaps) {
      popups.add(
        Popup(
          'UNPLUG ${plug.tapsTaken}/${Tuning.unplugTaps}',
          plug.x,
          plug.y - 40,
          color: const Color(0xFFFF5040),
          size: 18,
        ),
      );
      return;
    }
    plug.kill(DeathStyle.fade);
    final m = machine;
    if (m == null) return;
    final points = TargetKind.unplugSwitch.reward.$1 * multiplier;
    _addScore(points, TargetKind.unplugSwitch.reward.$2, Offset(m.x, m.y));
    _record(TargetKind.unplugSwitch, points);
    m
      ..tint = const Color(0xFF333333)
      ..tintAmount = 0.6;
    m.kill(DeathStyle.fade);
    machine = null;
    _explode(TargetKind.unplugSwitch, Offset(plug.x, plug.y));
    banners.add(
      GameBanner(
        'MACHINE UNPLUGGED.',
        subtitle: 'SERVICE RESUMES IN 6–8 BUSINESS DAYS.',
        font: GameText.deadpan,
        size: 30,
        color: const Color(0xFFFFCC4D),
        duration: 1.6,
      ),
    );
    sound.play(Sfx.unplug);
    haptics.success();
  }

  void _freezeWeapon(String why) {
    frozen = Tuning.freezeSeconds;
    freezes += 1;
    streak = 0;
    sound.play(Sfx.freeze);
    haptics.warning();
    popups.add(
      Popup(
        why,
        size.x / 2,
        groundY - 70,
        color: const Color(0xFFBFE6FF),
        size: 18,
      ),
    );
    popups.add(
      Popup(
        'WEAPON FROZEN!',
        size.x / 2,
        groundY - 40,
        color: const Color(0xFFBFE6FF),
        size: 22,
      ),
    );
  }

  // ------------------------------------------------------------------
  // Salad Revenge (you said NO to the speaker)
  // ------------------------------------------------------------------

  void _updateRevengeSalads(double dt) {
    if (revengeSaladsLeft <= 0) return;
    _revengeTimer -= dt;
    if (_revengeTimer > 0) return;
    _revengeTimer = 0.55;
    revengeSaladsLeft -= 1;
    final w = size.x;
    final fromLeft = _rng.nextBool();
    final t =
        _makeTarget(
            TargetKind.salad,
            'hazard_soggy_salad',
            w * 0.24,
            motion: Motion.patrol,
          )
          ..baseY = groundY - (groundY - horizonY) * rand(0.55, 1.2)
          ..vx = w * rand(0.18, 0.3) * (fromLeft ? 1 : -1)
          ..tint = const Color(0xFFFF3326)
          ..tintAmount = 0.3
          ..z = 19;
    t
      ..x = fromLeft ? -t.baseWidth : w + t.baseWidth
      ..y = t.baseY;
    targets.add(t);
    const hmph = ['HMPH.', 'RUDE.', "WE'RE HEALTHY.", 'WOW. OKAY.'];
    popups.add(
      Popup(
        hmph[_rng.nextInt(hmph.length)],
        fromLeft ? t.baseWidth : w - t.baseWidth,
        t.baseY - 40,
        size: 14,
        font: GameText.deadpan,
      ),
    );
  }

  // ------------------------------------------------------------------
  // Badges
  // ------------------------------------------------------------------

  // ------------------------------------------------------------------
  // 5-star polish pack
  // ------------------------------------------------------------------

  /// LOW BATTERY OUTLAW: real battery at or under 15% pays 1.5x Greasy Gold this run.
  void _checkBattery() {
    lowBatteryOutlaw = false;
    Battery().batteryLevel
        .then((level) {
          if (level > 0 &&
              level <= Tuning.lowBatteryPercent &&
              (phase == GamePhase.playing || phase == GamePhase.tutorial)) {
            lowBatteryOutlaw = true;
            banners.add(
              GameBanner(
                '⚡ LOW BATTERY OUTLAW! ⚡',
                subtitle: '(Battery at $level%) 1.5x GREASY GOLD ACTIVE!',
                size: 24,
                color: const Color(0xFFFFCC4D),
                duration: 2.2,
                yFraction: 0.24,
                band: const Color(0xFF2A1A05),
              ),
            );
            haptics.success();
          }
        })
        .catchError((Object _) {}); // no battery info (web/simulator): no buff
  }

  Rect get _alvieRect {
    final alvie = art['sidekick_alvie'];
    final aw = math.min(size.x * 0.26, 140.0);
    final ah = aw * alvie.height / alvie.width;
    final feet = size.y - safeArea.bottom - 4;
    return Rect.fromLTWH(aw * 0.45 - aw / 2, feet - ah, aw, ah);
  }

  bool get _canPetAlvie {
    if (phase == GamePhase.menu) {
      return overlays.isActive(ovTitle) &&
          ![
            ovShop,
            ovSettings,
            ovBadges,
            ovStats,
            ovIntro,
          ].any(overlays.isActive);
    }
    return (phase == GamePhase.playing || phase == GamePhase.tutorial) &&
        gameOverCountdown == null;
  }

  void _petAlvie() {
    _alvieBounce = 1;
    sound.play(Sfx.alvieMeow, rate: rand(0.9, 1.25));
    haptics.tap();
    _alviePets = realTime - _lastAlviePet < 0.7 ? _alviePets + 1 : 1;
    _lastAlviePet = realTime;
    final r = _alvieRect;
    popups.add(
      Popup(
        _alviePets.isOdd ? '*mrrow*' : '*tips hat*',
        r.center.dx + 10,
        r.top - 6,
        size: 13,
        font: GameText.deadpan,
      ),
    );
    if (_alviePets < Tuning.alviePetsForSecret) return;
    _alviePets = 0;
    alvieCool = true;
    sound.play(Sfx.tipJar);
    var message = 'ALVIE IS NOW WEARING SUNGLASSES.';
    if (!data.catPetRewarded) {
      data.markCatPetRewarded();
      data.addGold(Tuning.alvieSecretGold);
      _earn(Badge.catPetter, announce: false);
      message =
          '+${Tuning.alvieSecretGold} GREASY GOLD · BADGE: CERTIFIED CAT PETTER';
    }
    _announce('EMPLOYEE OF THE MONTH', message);
    haptics.success();
  }

  void _unlockHat(Hat hat) {
    if (!data.unlockHat(hat)) return;
    sound.play(Sfx.alvieMeow);
    _announce(
      'HAT UNLOCKED: ${hat.title.toUpperCase()}',
      'Equip it in the shop. 100% free.',
    );
  }

  /// A banner in-game, or a toast on the title screen (where banners would hide behind the menu).
  void _announce(String title, String subtitle) {
    if (phase == GamePhase.menu) {
      toast.value = '$title\n$subtitle';
      _toastTimer = 3;
    } else {
      banners.add(
        GameBanner(
          title,
          subtitle: subtitle,
          size: 24,
          color: const Color(0xFFFFCC4D),
          duration: 2,
          yFraction: 0.62,
        ),
      );
    }
  }

  void _earn(Badge badge, {bool announce = true}) {
    if (!data.unlockBadge(badge)) return;
    badgesThisRun.add(badge);
    sound.play(Sfx.alvieMeow);
    if (announce) {
      banners.add(
        GameBanner(
          'BADGE: ${badge.title.toUpperCase()}',
          font: GameText.western,
          size: 22,
          color: const Color(0xFFFFCC4D),
          duration: 1.8,
          yFraction: 0.62,
        ),
      );
      popups.add(
        Popup(
          '*mrrow*',
          60,
          _pattyFeet - 140,
          size: 14,
          font: GameText.deadpan,
        ),
      );
    }
    haptics.success();
  }

  // ------------------------------------------------------------------
  // Effects helpers
  // ------------------------------------------------------------------

  static const _neonColors = [
    Color(0xFFFF1A99),
    Color(0xFF33FFE6),
    Color(0xFFB3FF1A),
    Color(0xFFFFD91A),
    Color(0xFFA64DFF),
  ];
  Color _neon() => _neonColors[_rng.nextInt(_neonColors.length)];

  void _shake(double amount) {
    if (amount > _shakeAmount) _shakeAmount = amount;
    _shakeTime = 0.15;
  }

  void _updateShake(double dt) {
    if (_shakeTime > 0) {
      _shakeTime -= dt;
      final a = _shakeAmount * (_shakeTime / 0.15).clamp(0.0, 1.0);
      _shakeOffset = Offset(rand(-a, a), rand(-a, a));
    } else {
      _shakeOffset = Offset.zero;
      _shakeAmount = 0;
    }
  }

  void _spray(
    String asset,
    Offset at,
    int count,
    double width,
    double sMin,
    double sMax, {
    Color? tint,
  }) {
    if (debris.length > 200) return;
    final img = art[asset];
    for (var i = 0; i < count; i++) {
      debris.add(
        Debris(
          img,
          at.dx,
          at.dy,
          width * rand(0.7, 1.2),
          tint: tint,
          speedMin: sMin,
          speedMax: sMax,
        ),
      );
    }
  }

  void _splat(
    String asset,
    Offset at,
    double scale, {
    Color? tint,
    bool additive = false,
  }) {
    if (scale <= 0) return;
    splats.add(
      Splat(
        art[asset],
        at.dx,
        at.dy,
        size.x * 0.2 * scale,
        tint: tint,
        additive: additive,
      ),
    );
  }

  void _explode(TargetKind kind, Offset p, {double intensity = 1}) {
    final w = size.x;
    int n(int c) => math.max(1, (c * intensity).round());
    const crumb = Color(0xFFE09A4D);
    switch (kind) {
      case TargetKind.classic:
        _spray('flying_lettuce', p, n(4), w * 0.09, 250, 650);
        _spray('flying_pickle', p, n(3), w * 0.06, 250, 650);
        _spray('flying_cheese', p, n(3), w * 0.06, 250, 650);
        _spray('soft_dot', p, n(5), w * 0.035, 200, 550, tint: crumb);
      case TargetKind.doubleBacon:
        _spray('flying_lettuce', p, n(4), w * 0.09, 250, 700);
        _spray('flying_pickle', p, n(3), w * 0.06, 250, 700);
        _spray('flying_cheese', p, n(6), w * 0.065, 250, 700);
        _spray(
          'soft_dot',
          p,
          n(6),
          w * 0.04,
          200,
          600,
          tint: const Color(0xFF9E2E1A),
        );
      case TargetKind.boss:
        _spray('flying_lettuce', p, n(12), w * 0.11, 350, 950);
        _spray('flying_pickle', p, n(10), w * 0.07, 350, 950);
        _spray('flying_cheese', p, n(14), w * 0.08, 350, 950);
        _spray('soft_dot', p, n(16), w * 0.045, 300, 900, tint: crumb);
      case TargetKind.curlyFry:
        _spray(
          'soft_dot',
          p,
          n(16),
          w * 0.04,
          150,
          600,
          tint: const Color(0xFFFFCC4D),
        );
      case TargetKind.ghostPepper:
        _spray(
          'soft_dot',
          p,
          n(24),
          w * 0.05,
          300,
          900,
          tint: const Color(0xFFFF5914),
        );
        for (final c in _neonColors) {
          _spray('soft_dot', p, n(4), w * 0.04, 300, 900, tint: c);
        }
      case TargetKind.tumbleweed:
        _spray(
          'soft_dot',
          p,
          n(14),
          w * 0.035,
          150,
          550,
          tint: const Color(0xFF8C6133),
        );
      case TargetKind.ranch:
        _spray(
          'soft_dot',
          p,
          n(12),
          w * 0.05,
          200,
          600,
          tint: const Color(0xFFF7F2DC),
        );
      case TargetKind.debris:
        _spray(
          'soft_dot',
          p,
          n(8),
          w * 0.035,
          150,
          500,
          tint: const Color(0xFFF2EBD6),
        );
      case TargetKind.iceCreamMachine:
        _spray('thrown_bolt', p, n(10), w * 0.06, 300, 800);
        _spray(
          'soft_dot',
          p,
          n(14),
          w * 0.05,
          200,
          700,
          tint: const Color(0xFFFFFAEB),
        );
      case TargetKind.unplugSwitch:
        _spray(
          'soft_dot',
          p,
          n(14),
          w * 0.03,
          200,
          600,
          tint: const Color(0xFFFFCC4D),
        );
      case TargetKind.salad:
      case TargetKind.customer:
        break;
    }
  }

  // ------------------------------------------------------------------
  // Rendering
  // ------------------------------------------------------------------

  double get _hudTop => math.max(safeArea.top, 20) + 6;

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (!art.isLoaded) return;
    final w = size.x, h = size.y;
    final full = Rect.fromLTWH(0, 0, w, h);

    canvas.save();
    canvas.translate(_shakeOffset.dx, _shakeOffset.dy - deathPan);

    _drawImage(canvas, art['bg_desert_sunset'], _bgRect);
    if (feverBg > 0.01) {
      _drawImage(canvas, art['bg_fever'], _bgRect, opacity: feverBg);
    }
    if (nightShift && feverBg < 0.99) _drawNight(canvas, 1 - feverBg);

    final dot = art['soft_dot'];
    for (final d in dust.where((d) => !d.near)) {
      _drawImage(
        canvas,
        dot,
        Rect.fromCenter(
          center: Offset(d.x, d.y),
          width: d.size,
          height: d.size,
        ),
        opacity: d.alpha,
        tint: const Color(0xFFF5D19E),
      );
    }

    final sorted = targets.toList()..sort((a, b) => a.z.compareTo(b.z));
    for (final t in sorted) {
      t.render(canvas, art[t.asset]);
    }

    _drawSidekicks(canvas);
    _drawPatty(canvas);

    for (final d in dust.where((d) => d.near)) {
      _drawImage(
        canvas,
        dot,
        Rect.fromCenter(
          center: Offset(d.x, d.y),
          width: d.size,
          height: d.size,
        ),
        opacity: d.alpha,
        tint: const Color(0xFFF5D19E),
      );
    }
    for (final s in splats) {
      s.render(canvas);
    }
    for (final d in debris) {
      d.render(canvas);
    }
    for (final t in tracers) {
      t.render(canvas);
    }
    for (final f in flashes) {
      f.render(canvas);
    }
    for (final p in popups) {
      p.render(canvas);
    }
    canvas.restore();

    // Golden sepia grade (HIGH NOON)
    if (sepia > 0.01) {
      canvas.drawRect(
        full,
        Paint()
          ..color = Color.fromRGBO(
            255,
            (255 * (1 - 0.18 * sepia)).round(),
            (255 * (1 - 0.48 * sepia)).round(),
            1,
          )
          ..blendMode = BlendMode.multiply,
      );
    }
    // Fiery FEVER-DREAM border
    if (feverBg > 0.01) {
      final flicker = 0.75 + 0.25 * math.sin(realTime * 30);
      canvas.drawRect(
        full.deflate(6),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 26
          ..color = const Color(0xFFFF7314).withValues(alpha: feverBg * flicker)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
      );
      canvas.drawRect(
        full.deflate(2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..color = const Color(0xFFFFD94D)
              .withValues(alpha: feverBg * flicker),
      );
    }
    // SUPERSIZED red edge glow
    if (supersized && phase != GamePhase.menu) {
      final pulse = 0.55 + 0.25 * math.sin(realTime * 6);
      canvas.drawRect(
        full.deflate(4),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 18
          ..color = const Color(0xFFE6140D).withValues(alpha: pulse)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
    }
    // Red vignette flash
    if (vignette > 0.01) {
      canvas.drawRect(
        full,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(w / 2, h / 2),
            math.sqrt(w * w + h * h) / 2,
            [
              const Color(0x00CC0000),
              const Color(0x00CC0000),
              Color.fromRGBO(190, 0, 0, 0.85 * vignette.clamp(0.0, 1.0)),
            ],
            const [0, 0.45, 1],
          ),
      );
    }
    // Cinematic letterbox bars
    if (letterbox > 0.01) {
      final bar = (math.max(56, h * 0.1) + safeArea.top) * letterbox;
      final bottomBar = (math.max(56, h * 0.1) + safeArea.bottom) * letterbox;
      final black = Paint()..color = const Color(0xFF000000);
      canvas.drawRect(Rect.fromLTWH(0, 0, w, bar), black);
      canvas.drawRect(Rect.fromLTWH(0, h - bottomBar, w, bottomBar), black);
    }

    _drawRanch(canvas);

    if (phase != GamePhase.menu && phase != GamePhase.loading) _drawHud(canvas);
    for (final b in banners) {
      b.render(canvas, screen);
    }
  }

  void _drawImage(
    Canvas canvas,
    ui.Image img,
    Rect dst, {
    double opacity = 1,
    Color? tint,
    BlendMode? blend,
  }) {
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0));
    if (tint != null) {
      paint.colorFilter = ColorFilter.mode(tint, BlendMode.modulate);
    }
    if (blend != null) paint.blendMode = blend;
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      dst,
      paint,
    );
  }

  /// Night Shift: darker dusk/night lighting, a moon and a few stars.
  void _drawNight(Canvas canvas, double amount) {
    final w = size.x, h = size.y;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..color = Color.fromRGBO(110, 125, 200, amount)
        ..blendMode = BlendMode.multiply,
    );
    final moon = Offset(w * 0.84, h * 0.27);
    canvas.drawCircle(
      moon,
      46,
      Paint()
        ..color = Color.fromRGBO(220, 230, 255, 0.25 * amount)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24),
    );
    canvas.drawCircle(
      moon,
      26,
      Paint()..color = Color.fromRGBO(240, 244, 255, 0.95 * amount),
    );
    final star = Paint()..color = Color.fromRGBO(255, 255, 255, 0.8 * amount);
    for (var i = 0; i < 40; i++) {
      final x = (math.sin(i * 12.9898) * 43758.5453) % 1;
      final y = (math.sin(i * 78.233) * 12345.678) % 1;
      final twinkle = 0.6 + 0.4 * math.sin(realTime * 2 + i);
      canvas.drawCircle(
        Offset(x.abs() * w, y.abs() * h * 0.5),
        1.2 * twinkle,
        star,
      );
    }
  }

  void _drawSidekicks(Canvas canvas) {
    final w = size.x;
    final feet = size.y - safeArea.bottom - 4;
    // Alvie rocks in her chair, bottom-left.
    final alvie = art['sidekick_alvie'];
    final aw = math.min(w * 0.26, 140.0);
    final ah = aw * alvie.height / alvie.width;
    canvas.save();
    canvas.translate(aw * 0.45, feet);
    canvas.rotate(math.sin(realTime * 3.4) * 0.06 - _alvieBounce * 0.12);
    final hop = math.sin(_alvieBounce * math.pi) * 10;
    canvas.translate(0, -hop);
    canvas.scale(1 + _alvieBounce * 0.05, 1 - _alvieBounce * 0.05);
    _drawImage(canvas, alvie, Rect.fromLTWH(-aw / 2, -ah, aw, ah));
    if (alvieCool) {
      // Tiny sunglasses. Employee of the Month.
      final shades = Paint()..color = const Color(0xF0101010);
      final eyeY = -ah + ah * Tuning.alvieEyesY;
      for (final ex in [Tuning.alvieLeftEyeX, Tuning.alvieRightEyeX]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(-aw / 2 + aw * ex, eyeY),
              width: aw * 0.15,
              height: aw * 0.09,
            ),
            const Radius.circular(4),
          ),
          shades,
        );
      }
      canvas.drawLine(
        Offset(-aw / 2 + aw * Tuning.alvieLeftEyeX, eyeY),
        Offset(-aw / 2 + aw * Tuning.alvieRightEyeX, eyeY),
        shades..strokeWidth = 2,
      );
    }
    canvas.restore();
    // The pony waits patiently with the order, bottom-right.
    final pony = art['mount_pony'];
    final pw = math.min(w * 0.36, 200.0);
    final ph =
        pw * pony.height / pony.width * (1 + 0.02 * math.sin(realTime * 2.2));
    _drawImage(
      canvas,
      pony,
      Rect.fromLTWH(w - pw * 0.88, feet - ph + 2, pw, ph),
    );
  }

  void _drawPatty(Canvas canvas) {
    final img = art[shootPose > 0 ? 'patty_shoot' : 'patty_idle'];
    final pw = pattyWidth;
    final ph = _pattyHeight;
    final feet = _pattyFeet;
    canvas.save();
    var dx = size.x / 2;
    if (clogged) {
      dx += math.sin(realTime * 60) * 3; // she's furiously shaking the bottle
    }
    canvas.translate(dx, feet);
    if (gameOverCountdown != null || phase == GamePhase.gameOver) {
      final t = phase == GamePhase.gameOver
          ? 1.0
          : (1 - (gameOverCountdown! / 1.8)).clamp(0.0, 1.0) * 1.6;
      canvas.rotate(-math.pi / 2 * 0.95 * t.clamp(0.0, 1.0));
    }
    final recoil = shootPose > 0.1 ? 0.97 : 1.0;
    canvas.scale(1, recoil);
    _drawImage(
      canvas,
      img,
      Rect.fromLTWH(-pw / 2, -ph, pw, ph),
      tint: frozen > 0 ? const Color(0xFFA6D9FF) : null,
    );
    final hat = data.equippedHat;
    if (hat != null) {
      final img = art[hat.asset];
      final hx = -pw / 2 + pw * Tuning.hatCenterX;
      final hatTop = -ph + ph * Tuning.hatTopY;
      final (width, lift) = switch (hat) {
        Hat.paperCrown => (pw * 0.30, 0.75), // perched on top of her cowboy hat
        Hat.tinFoil => (pw * 0.30, 0.55), // pointy foil over the hat
        Hat.lettuceWig => (pw * 0.50, -0.35), // draped over her hair
      };
      final hh = width * img.height / img.width;
      _drawImage(
        canvas,
        img,
        Rect.fromLTWH(hx - width / 2, hatTop - hh * lift, width, hh),
      );
    }
    canvas.restore();
  }

  void _drawRanch(Canvas canvas) {
    final lens = art['splat_ranch_lens'];
    for (final s in smudges) {
      canvas.drawLine(
        s.from,
        s.to,
        Paint()
          ..color = Color.fromRGBO(250, 245, 225, 0.22 * (s.life / 2.2))
          ..strokeWidth = s.width
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }
    for (final g in ranchGlobs) {
      canvas.save();
      canvas.translate(g.x, g.y);
      canvas.rotate(g.rotation);
      final grow = (g.age / 0.08).clamp(0.25, 1.0);
      final s = g.size * grow;
      _drawImage(
        canvas,
        lens,
        Rect.fromCenter(center: Offset(0, g.age * 1.6), width: s, height: s),
        opacity: g.opacity,
      );
      canvas.restore();
    }
  }

  void _drawHud(Canvas canvas) {
    final w = size.x;
    final top = _hudTop;
    GameText.draw(
      canvas,
      '$score',
      Offset(18, top),
      size: 34,
      anchor: TextAnchor.topLeft,
    );
    GameText.draw(
      canvas,
      'BEST ${math.max(data.highScore, score)}',
      Offset(20, top + 42),
      size: 12,
      color: const Color(0xCCFFFFFF),
      anchor: TextAnchor.topLeft,
    );
    final hat = art['ui_cowboy_hat_life'];
    for (var i = 0; i < Tuning.startingLives; i++) {
      final hw = 30.0, hh = hw * hat.height / hat.width;
      _drawImage(
        canvas,
        hat,
        Rect.fromLTWH(20 + i * 36.0, top + 62, hw, hh),
        opacity: i < lives ? 1 : 0.2,
      );
    }

    // Pause button
    final pause = Offset(w - 36, top + 20);
    canvas.drawCircle(pause, 19, Paint()..color = const Color(0x59000000));
    canvas.drawCircle(
      pause,
      19,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0x99FFFFFF),
    );
    final bar = Paint()..color = const Color(0xFFFFFFFF);
    canvas.drawRect(
      Rect.fromCenter(center: pause - const Offset(5, 0), width: 4, height: 14),
      bar,
    );
    canvas.drawRect(
      Rect.fromCenter(center: pause + const Offset(5, 0), width: 4, height: 14),
      bar,
    );

    // Greasy Gold
    final coin = art['icon_greasy_gold'];
    final goldSize = GameText.draw(
      canvas,
      '+$goldEarned',
      Offset(w - 18, top + 46),
      size: 18,
      color: const Color(0xFFFFCC4D),
      anchor: TextAnchor.topRight,
    );
    _drawImage(
      canvas,
      coin,
      Rect.fromLTWH(w - 18 - goldSize.width - 28, top + 46, 24, 24),
    );
    GameText.draw(
      canvas,
      wave == 0 ? 'TUTORIAL' : 'WAVE $wave',
      Offset(w - 18, top + 74),
      size: 12,
      color: const Color(0xCCFFFFFF),
      anchor: TextAnchor.topRight,
    );

    // Status line
    String? status;
    var statusColor = const Color(0xFFFFFFFF);
    if (isFever) {
      status =
          'FEVER-DREAM · x${Tuning.feverMultiplier} · ${feverRemaining.ceil()}';
      statusColor = _neonColors[(realTime * 8).floor() % _neonColors.length];
    } else if (isHighNoon) {
      status = 'HIGH NOON · 2X · ${highNoonRemaining.ceil()}';
      statusColor = const Color(0xFFFFCC4D);
    } else if (streak >= 2) {
      status = 'STREAK $streak/${Tuning.highNoonStreak}';
    } else if (supersized) {
      status = 'SUPERSIZED · ${Tuning.supersizeGold}X GOLD';
      statusColor = const Color(0xFFFF6B4D);
    } else if (nightShift) {
      status = 'NIGHT SHIFT · 2X GREASY GOLD';
      statusColor = const Color(0xFF9FC2FF);
    } else if (lowBatteryOutlaw) {
      status = '⚡ LOW BATTERY OUTLAW · 1.5X GOLD';
      statusColor = const Color(0xFFFFCC4D);
    }
    if (status != null) {
      GameText.draw(
        canvas,
        status,
        Offset(w / 2, top + 110),
        size: 17,
        color: statusColor,
      );
    }

    // Boss meters
    if (wavePart == WavePart.managersSpecial && boss != null && !boss!.dead) {
      _meter(
        canvas,
        "THE MANAGER'S SPECIAL",
        boss!.hp / boss!.maxHp,
        top + 146,
        const Color(0xFFD91F14),
      );
    } else if (wavePart == WavePart.angryCustomer) {
      _meter(
        canvas,
        'CALMED DOWN',
        calmMeter,
        top + 146,
        const Color(0xFF4DCC66),
      );
      final dots = List.generate(
        Tuning.complaintsPerHat,
        (i) => i < complaints ? '●' : '○',
      ).join();
      GameText.draw(
        canvas,
        'COMPLAINT METER $dots',
        Offset(w / 2, top + 172),
        size: 13,
      );
    }

    // Sauce pressure (clog heat) above Patty
    if (weapon.canClog && heat > 0.02 && !clogged) {
      final barW = 120.0;
      final y = _pattyFeet - _pattyHeight - 18;
      final r = Rect.fromLTWH(w / 2 - barW / 2, y, barW, 8);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(4)),
        Paint()..color = const Color(0x99000000),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(r.left, r.top, barW * heat.clamp(0.0, 1.0), 8),
          const Radius.circular(4),
        ),
        Paint()
          ..color = Color.lerp(
            const Color(0xFFFFCC4D),
            const Color(0xFFE61A0D),
            heat,
          )!,
      );
      GameText.draw(
        canvas,
        'SAUCE PRESSURE',
        Offset(w / 2, y - 10),
        size: 10,
        font: GameText.deadpan,
      );
    }

    // CLOGGED! SHAKE THE BOTTLE!
    if (clogged) {
      final cy = size.y * 0.42;
      final blink =
          0.4 + 0.6 * (0.5 + 0.5 * math.cos(realTime * math.pi * 2 / 0.44));
      canvas.drawRect(
        Rect.fromCenter(center: Offset(w / 2, cy), width: w, height: 150),
        Paint()..color = const Color(0xE0990805),
      );
      final icon = weapon.iconAsset;
      if (icon != null) {
        final img = art[icon];
        canvas.save();
        canvas.translate(w * 0.17, cy);
        canvas.rotate(math.sin(realTime * 40) * 0.3);
        _drawImage(
          canvas,
          img,
          Rect.fromCenter(
            center: Offset.zero,
            width: 70,
            height: 70 * img.height / img.width,
          ),
        );
        canvas.restore();
      }
      final tapMode =
          data.noShakeMode ||
          (!_sensorAlive && realTime - _clogStartedAt > 1.5);
      GameText.draw(
        canvas,
        'CLOGGED!',
        Offset(w / 2 + 30, cy - 36),
        size: 42,
        opacity: blink,
      );
      GameText.draw(
        canvas,
        tapMode
            ? 'TAP THE GUN ${Tuning.tapsToUnclog} TIMES!'
            : 'SHAKE THE BOTTLE!',
        Offset(w / 2 + 30, cy + 4),
        size: 19,
        color: const Color(0xFFFFD94D),
        font: GameText.deadpan,
      );
      final total = tapMode ? Tuning.tapsToUnclog : Tuning.shakesToUnclog;
      final filled = (unclogProgress * total).floor().clamp(0, total);
      GameText.draw(
        canvas,
        '${tapMode ? 'TAP' : 'SHAKE'} ${'●' * filled}${'○' * (total - filled)}',
        Offset(w / 2 + 30, cy + 40),
        size: 20,
      );
    }

    // Tutorial speaker banner
    if (tutorialText != null) {
      final r = Rect.fromLTWH(14, size.y * 0.2, w - 28, 86);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(12)),
        Paint()..color = const Color(0xE61A120A),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(12)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFFD9A83A),
      );
      final jitter = Offset(rand(-1, 1), rand(-0.5, 0.5));
      GameText.draw(
        canvas,
        tutorialText!,
        r.center + jitter,
        size: 18,
        font: GameText.deadpan,
        maxWidth: w - 60,
        opacity: 0.85 + 0.15 * math.sin(realTime * 40),
      );
    }
  }

  void _meter(Canvas canvas, String label, double fill, double y, Color color) {
    final w = size.x;
    final barW = w * 0.72;
    final r = Rect.fromLTWH(w / 2 - barW / 2, y, barW, 14);
    canvas.drawRect(r, Paint()..color = const Color(0xB3000000));
    canvas.drawRect(
      Rect.fromLTWH(
        r.left + 2,
        r.top + 2,
        (barW - 4) * fill.clamp(0.0, 1.0),
        10,
      ),
      Paint()..color = color,
    );
    GameText.draw(canvas, label, Offset(w / 2, y - 12), size: 14);
  }

  @override
  void onRemove() {
    _stopShakeSensor();
    super.onRemove();
  }
}

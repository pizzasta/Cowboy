import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart' show AppLifecycleState, Curves;

import 'package:flame/game.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:flutter/foundation.dart';

export 'alvie_dialogue.dart';
export 'daily_special.dart';
export 'interactive_props.dart';
export 'linda.dart';
export 'shift_modifiers.dart';
export 'ufo.dart';
export 'game_state.dart';
export 'key_art_layout.dart';

import 'components/effects.dart';
import 'components/game_text.dart';
import 'targets.dart';
import 'chapters.dart';
import 'alien_scenes.dart';
import 'ambience.dart';
import 'lighting.dart';
import 'alvie_dialogue.dart';
import 'banter.dart';
import 'daily_special.dart';
import 'game_data.dart';
import 'game_state.dart';
import 'haptics.dart';
import 'interactive_props.dart';
import 'key_art_layout.dart';
import 'linda.dart';
import 'motion.dart';
import 'shift_modifiers.dart';
import 'sound_manager.dart';
import 'sprite_loader.dart';
import 'story_director.dart';
import 'tiny_aliens.dart';
import 'tuning.dart';
import 'ufo.dart';
import 'ufo_linda_demo.dart';
import 'voice_director.dart';

enum WavePart { regular, bossWarning, managersSpecial, angryCustomer, cleared }

enum DeathCause {
  classic,
  doubleBacon,
  slider,
  boss,
  salad,
  customer,

  /// She shot the customer. The second salad.
  shotCustomer,
  unknown,
}

/// How the story ends. [justice] is the normal Wave 10 ending; the rest are secrets.
enum Ending {
  justice('Justice Was Served'),
  healthy('Healthy Choices'),
  alvie('Alvie Takes Over'),
  flawless('Flawless Order'),
  // Wave 25 at Corporate: the twist (and the way into Chapter 10).
  corporate('Linda Was Corporate'),
  // Wave 30 aboard the Mothership: the story's real ending.
  mothership('The Final Pickle');

  const Ending(this.title);
  final String title;
}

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
    this.traitor = false,
    this.nextGoal,
    this.weaponNote,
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

  /// Stamped "TRAITOR TO THE DRIVE-THRU" (the Healthy Choices ending).
  final bool traitor;

  /// The closest thing still to earn (see [GameData.nextGoal]).
  final String? nextGoal;

  /// What the equipped weapon's advantage did this run, if anything.
  final String? weaponNote;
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
  math.Random _rng = math.Random(); // re-seeded by the test bot (?seed=)

  // ------------------------------------------------------------------
  // The broken vending machine. Tokens are EARNED ONLY (1 per 20 burgers):
  // no purchases, no paid random rewards, nothing that touches real money.
  // ------------------------------------------------------------------
  int _vendingTokens = 0;
  int _vendingKills = 0;
  int _vendingWave = -1;
  double _vendingTime = 0;
  double _vendingJiggle = 0;

  /// The cabinet rocks on its base after a tap (radians), underdamped so it
  /// wobbles a few times and settles.
  final Spring _vendRock = Spring(stiffness: 140, damping: 5);

  /// Prizes falling out of the slot: (asset, x, y, vx, vy, spin, rot, age).
  final List<_VendDrop> _vendDrops = [];
  int _vendingTaps = 0;
  bool _vendingHatGiven = false; // at most one hat per run: no farming
  String? _lastVendMsg;
  static const _vendingStay = 14.0;

  static const _vendMessages = [
    'OUT OF ORDER.',
    'TRY AGAIN.',
    'NO REFUNDS.',
    'PROCESSING... PROBABLY.',
    'PLEASE HIT MACHINE AGAIN.',
    'MANAGEMENT HAS BEEN NOTIFIED.',
    'YOUR COMPLAINT HAS BEEN IGNORED.',
    'EXPIRED BUT STILL EDIBLE.',
  ];

  bool get _vendingShowing =>
      _vendingTime > 0 && _inAction && wavePart == WavePart.regular;

  /// Roadside, right of the road, in front of the scenery and clear of Patty.
  Rect get _vendingRect {
    final img = art['encounter_vending'];
    final w = math.min(size.x * 0.17, 82.0);
    final h = w * img.height / img.width;
    final feet = horizonY + (groundY - horizonY) * 0.62;
    return Rect.fromLTWH(size.x - w - 10, feet - h, w, h);
  }

  void _updateVending(double dt) {
    if (!_inAction || gameOverCountdown != null) return;
    _vendingJiggle = math.max(0.0, _vendingJiggle - dt);
    _vendRock.update(dt);
    if (_vendDrops.isNotEmpty) {
      // Drops only exist once the machine (and its art) has appeared.
      final floor = _vendingRect.bottom - 4;
      _vendDrops.removeWhere((d) => !d.update(dt, floor));
    }
    _vendingTime = math.max(0.0, _vendingTime - dt);
    if (_vendingShowing && _rng.nextDouble() < dt * 0.6) {
      // An occasional spark from the coin slot.
      final r = _vendingRect;
      _spray(
        'soft_dot',
        Offset(r.right - r.width * 0.25, r.top + r.height * 0.45),
        4,
        size.x * 0.012,
        60,
        200,
        tint: const Color(0xFFFFE27A),
      );
      if (_rng.nextDouble() < 0.4) sound.play(Sfx.spark, volume: 0.35);
    }
    if (wavePart == WavePart.regular &&
        !_firstShift &&
        wave >= Tuning.vendingFromWave &&
        wave != _vendingWave &&
        _vendingTokens > 0 &&
        waveClock >= 8 &&
        !_encounterBusy(except: 'vending') &&
        _eventCalm &&
        art.hasCustom('encounter_vending')) {
      _vendingWave = wave;
      _vendingTime = _vendingStay;
      _vendingTaps = 0;
      _lindaFound(
        'event.vending',
        'MECHANICAL FAILURE',
        'A broken vending machine. Tap it 3 times.',
      );
      if (!data.save.handbookDiscoveries.contains('event.vending.seen_tip')) {
        data.save.discover('event.vending.seen_tip');
      } else {
        _announce(
          'BROKEN VENDING MACHINE',
          'Tokens: $_vendingTokens. Tap the machine 3 times.',
        );
      }
    }
  }

  String _vendMessage() {
    var m = _vendMessages[_rng.nextInt(_vendMessages.length)];
    if (m == _lastVendMsg) {
      m = _vendMessages[(_vendMessages.indexOf(m) + 1) % _vendMessages.length];
    }
    return _lastVendMsg = m;
  }

  /// Tap 1: it shakes. Tap 2: it rattles and errors. Tap 3: it pays out
  /// (and eats one token). Never fires a shot or breaks a combo.
  bool _tapVending(Offset p) {
    if (!_vendingShowing || _vendingTokens <= 0) return false;
    final r = _vendingRect;
    if (!r.inflate(6).contains(p)) return false;
    _vendingJiggle = 0.3;
    haptics.tap();
    _vendingTaps++;
    // Each tap hits harder: a nudge, a rattle, then a real whack.
    final side = p.dx < r.center.dx ? 1.0 : -1.0; // pushed away from the tap
    _vendRock.impulse(side * (0.35 + 0.3 * _vendingTaps) * MotionPrefs.scale);
    if (_vendingTaps < 3) {
      sound.play(
        _vendingTaps == 1 ? Sfx.metalHit : Sfx.vendRattle,
        volume: 0.8,
      );
      popups.add(
        _obtainPopup(
          _vendMessage(),
          r.center.dx - 20,
          r.top - 8,
          size: 12,
          font: GameText.deadpan,
          color: _vendingTaps == 2
              ? const Color(0xFFFF6B4D)
              : const Color(0xFFFFFFFF),
        ),
      );
      return true;
    }
    _vendingTokens--;
    _vendingTaps = 0;
    if (_vendingTokens <= 0) _vendingTime = 0; // out of tokens: it fades away
    sound.play(Sfx.vending);
    haptics.success();
    final prize = _vendingReward(Offset(r.center.dx, r.top));
    // The prize drops out of the slot, falls and bounces.
    _vendDrops.add(
      _VendDrop(
        prize,
        r.left + r.width * 0.5,
        r.top + r.height * 0.74,
        rand(-40, 40),
      ),
    );
    return true;
  }

  /// Pays out and returns the art for the prize that drops out.
  String _vendingReward(Offset at) {
    _lindaFound(
      'award.percussive_maintenance',
      'PERCUSSIVE MAINTENANCE',
      'It actually worked.',
    );
    final uses = data.save.getInt('yp.vendingUses') + 1;
    data.save.setInt('yp.vendingUses', uses);
    if (uses >= 10) {
      _lindaFound(
        'award.loyal_customer',
        'LOYAL CUSTOMER',
        '10 trips to a broken machine.',
      );
    }
    if (_rng.nextDouble() < 0.5) alvieSay(AlvieMoment.vending, force: true);
    final hatOk =
        !_vendingHatGiven && !_mod(ShiftModifier.noRefunds) && lives < maxLives;
    final roll = _rng.nextDouble();
    if (roll < 0.05) {
      _addScore(100, 60, at);
      _lindaFound(
        'award.jackpot_justice',
        'JACKPOT JUSTICE',
        'The rare jackpot.',
      );
      _announce(
        'JACKPOT!',
        '${baseGold(60)} base Greasy Gold. Do not tell Linda.',
      );
      return 'gold_sacks';
    } else if (roll < 0.17 && hatOk) {
      _vendingHatGiven = true;
      lives++;
      _announce('A SPARE HAT?', 'Apparently it sells hats now.');
      return 'ui_cowboy_hat_life';
    } else if (roll < 0.32) {
      // Temporary power-up: High Noon in a can.
      streak = Tuning.highNoonStreak;
      _checkHighNoon();
      _announce('HIGH NOON IN A CAN', 'Expired. Still works.');
      return 'powerup_ghost_pepper';
    } else if (roll < 0.47) {
      data.save.discover('vending.expired_coupon');
      _lindaFound(
        'award.questionable_purchase',
        'QUESTIONABLE PURCHASE',
        'An expired coupon.',
      );
      _addScore(20, 5, at);
      _announce('EXPIRED COUPON', '"10% off nothing." +${baseGold(5)} gold');
      return 'thrown_receipt';
    } else if (roll < 0.58) {
      data.save.discover('vending.mystery_receipt');
      _addScore(20, 5, at);
      _announce(
        'CLASSIFIED RECEIPT',
        'Supplier name: [REDACTED]. +${baseGold(5)} gold',
      );
      return 'thrown_receipt';
    } else if (roll < 0.66) {
      final left = Collectible.values
          .where((c) => !data.save.handbookDiscoveries.contains(c.saveId))
          .toList();
      if (left.isNotEmpty) {
        final c = left[_rng.nextInt(left.length)];
        data.save.discover(c.saveId);
        _announce('MYSTERY COLLECTIBLE', c.title);
      } else {
        _addScore(30, 10, at);
        _announce(
          'MYSTERY SNACK',
          'Crunchy Cactus Spikes. +${baseGold(10)} gold',
        );
      }
    } else {
      final g = 10 + 5 * _rng.nextInt(3);
      _addScore(30, g, at);
      _announce(
        'EXACT CHANGE ONLY',
        'It gave you ${baseGold(g)} base gold anyway.',
      );
    }
    return 'icon_greasy_gold';
  }

  void _drawVending(Canvas canvas) {
    for (final d in _vendDrops) {
      final img = art[d.asset];
      const size = 30.0;
      canvas.save();
      canvas.translate(d.x, d.y - size * 0.4);
      canvas.rotate(d.rot);
      _drawImage(
        canvas,
        img,
        Rect.fromCenter(
          center: Offset.zero,
          width: size,
          height: size * img.height / img.width,
        ),
        opacity: d.alpha,
      );
      canvas.restore();
    }
    if (!_vendingShowing || !art.hasCustom('encounter_vending')) return;
    final base = _vendingRect;
    final fadeIn = ((_vendingStay - _vendingTime) / 0.4).clamp(0.0, 1.0);
    final fadeOut = (_vendingTime / 0.6).clamp(0.0, 1.0);
    final a = math.min(fadeIn, fadeOut);
    final m = MotionPrefs.scale;
    final hum = math.sin(realTime * 30) * 0.6 * m; // it hums
    // A fast internal rattle on top of the slower rock of the whole cabinet.
    final r = base.shift(
      Offset(math.sin(realTime * 80) * _vendingJiggle * 8 * m + hum, 0),
    );
    _contactShadow(canvas, Offset(r.center.dx, r.bottom - 2), r.width, a: a);
    canvas.save();
    // Rocks on whichever bottom corner it tips onto.
    final rock = _vendRock.value * 0.5;
    final pivot = Offset(rock >= 0 ? r.right : r.left, r.bottom);
    canvas.translate(pivot.dx, pivot.dy);
    canvas.rotate(rock);
    canvas.translate(-pivot.dx, -pivot.dy);
    _drawImage(canvas, art['encounter_vending'], r, opacity: a);
    // Flickering cabinet light behind the glass.
    final flicker =
        (!data.reducedFlashing &&
            // An occasional dying-bulb stutter (well under 3 a second).
            (math.sin(realTime * 7) > 0.9 || math.sin(realTime * 2.3) > 0.97))
        ? 0.0
        : 1.0;
    canvas.drawRect(
      Rect.fromLTWH(
        r.left + r.width * 0.12,
        r.top + r.height * 0.16,
        r.width * 0.5,
        r.height * 0.55,
      ),
      Paint()
        ..color = Color.fromRGBO(255, 245, 200, 0.12 * flicker * a)
        ..blendMode = BlendMode.screen,
    );
    canvas.restore();
    // Token badge
    final badge = Rect.fromCenter(
      center: Offset(r.center.dx, r.top - 12),
      width: 74,
      height: 18,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(badge, const Radius.circular(9)),
      Paint()..color = Color.fromRGBO(30, 20, 12, 0.85 * a),
    );
    GameText.draw(
      canvas,
      'TOKENS: $_vendingTokens',
      badge.center,
      size: 10,
      color: Color.fromRGBO(255, 214, 120, a),
      font: GameText.deadpan,
    );
    if (_vendingTaps > 0) {
      GameText.draw(
        canvas,
        '${3 - _vendingTaps} MORE',
        Offset(r.center.dx, r.bottom + 10),
        size: 10,
        color: Color.fromRGBO(255, 255, 255, a),
        font: GameText.deadpan,
      );
    }
  }

  // ------------------------------------------------------------------
  // The UFO abduction (rare, harmless; see ufo.dart)
  // ------------------------------------------------------------------
  UfoEncounter? _ufo;
  Target? _ufoVictim;
  double _ufoVictimY = 0;

  /// Where Linda was standing when the beam found her.
  double _lindaUfoGround = 0;

  /// The Linda abduction happens at most once a run.
  bool _lindaUfoThisRun = false;

  /// Alvie, Patty and Linda take turns: one line at a time (banter.dart).
  final Banter banter = Banter();

  /// The world going on behind the fight (see Ambience).
  late final Ambience ambience = Ambience()..onSightSeen = _sightSeen;

  /// Where the camera leans (-1 left .. 1 right), following your aim.
  double _parallax = 0;

  /// Brief light from gunfire on the scenery.
  final LightPool lights = LightPool();

  /// Seconds until this wave's rare sight (null: none this wave).
  double? _sightIn;

  /// The background's own dice, so it never shifts the fight's.
  final math.Random _sceneryRng = math.Random();

  /// Everyone's voice, one at a time (see VoiceDirector).
  late VoiceDirector voice = VoiceDirector(sound);

  /// Linda and the stranded aliens' scene at this location, if one's on.
  AlienScene? alienScene;
  final Set<AlienSceneKind> _scenesThisRun = {};

  /// The UFO took Linda earlier this run (for callbacks).
  bool _lindaTakenThisRun = false;

  /// The aliens have landed in some run: from then on they turn up at the
  /// gas station and the fair.
  bool get aliensKnown =>
      _demoAliens || data.save.handbookDiscoveries.contains(aliensEntry);

  /// The aliens have landed. A demo or playtest scene (?encounter=...)
  /// only pretends so for its own page: it never writes story progress to
  /// the player's real save, or the normal game would think the story had
  /// been told and the first UFO would never come.
  void _aliensLanded() {
    if (_demoScene.isEmpty) {
      data.save.discover(aliensEntry);
    } else {
      _demoAliens = true;
    }
  }

  bool _demoAliens = false;
  static const aliensEntry = 'story.aliens';

  /// The story's first chapter (the UFO takes Linda at the Drive-Thru) is
  /// a sure thing in the player's first Wave 1, the very first shift
  /// included, and stays due until it has been seen (a shift lost before
  /// the saucer came owes it to the next one). Wave 1 waits for it (see
  /// [_storyUfoHolds]). After that it's back to a rare surprise.
  ///
  /// "Rare" used to mean never in practice: the rare-event timer starts at
  /// 150 s or more, and the Drive-Thru is over before then. So once the
  /// story has been told, each later shift rolls once (on the scenery
  /// stream, not the gameplay one) for an encore: about one shift in six.
  /// Nothing in the difficulty settings or the event pacing touches either.
  bool get _storyUfoDue =>
      (!aliensKnown || _lindaUfoEncore) &&
      _ufoDemo == null && // the scripted QA scene runs its own saucer
      art.hasCustom('encounter_ufo');

  /// Wave 1 doesn't end while the story's abduction is still owed or still
  /// playing (the saucer, the tractor beam, the parade), up to
  /// [Tuning.storyUfoHold] seconds past the usual length.
  bool get _storyUfoHolds =>
      _lindaUfoWave &&
      ((_storyUfoDue && !_lindaUfoThisRun) ||
          lindaShow ||
          (_wander != null && !_wander!.finished)) &&
      waveClock < Tuning.waveLength + Tuning.storyUfoHold;

  /// Time the story's countdown has spent waiting for a quiet road.
  double _storyUfoWaited = 0;
  double? _storyUfoIn;

  /// This shift gets the abduction again (see [_storyUfoDue]).
  bool _lindaUfoEncore = false;

  /// Tests: fixes the encore's roll (0 always, 1 never).
  @visibleForTesting
  double? debugEncoreRoll;

  // ---- The Story Director (see story_director.dart) ----

  /// Wave 1's story this shift: Linda wanders on, looks around, wanders
  /// back, and (in a lull) the UFO comes for her. Null when not due.
  LindaWander? _wander;

  /// Tests: every story moment that began this session, and the state of
  /// play when it did (the campaign audit reads it).
  @visibleForTesting
  final List<Map<String, Object>> debugStoryLog = [];

  /// Tests: where the story is (pacing, hats).
  @visibleForTesting
  StoryStage get debugStoryStage => _storyStage;

  void _logStory(String what, {bool fallback = false}) {
    if (!_botHarness) return;
    final m = _storyMoment;
    debugStoryLog.add({
      'wave': wave,
      'what': what,
      'clock': waveClock,
      'part': wavePart.name,
      'fallback': fallback,
      'enemies': m.enemies,
      'hazard': m.hazard,
      'boss': _isBossOnScreen,
      'announcing': m.announcing,
      'fever': m.fever,
    });
  }

  /// Tests: the bot hears the story's conversations too (the balance
  /// simulations leave them out).
  @visibleForTesting
  bool debugStoryInHarness = false;

  /// Tests: whether Wave [n] has a story conversation to tell.
  @visibleForTesting
  bool debugHasStoryBeat(int n) => _storyBeat(n) != null;

  /// Tests: Wave 1's story, if it's on this shift.
  @visibleForTesting
  LindaWander? get debugWander => _wander;

  /// Recent shooting (shots in about the last two seconds).
  double _shotHeat = 0;

  /// Hats are safe until then (the end of a moment worth watching).
  double _storyGraceUntil = 0;

  /// This frame's step (the story's waits count in it).
  double _lastDt = 0;

  /// Seconds the next scene / conversation has waited for a lull.
  double _sceneWaited = 0, _beatWaited = 0;

  /// The conversation now playing is one of the story's (and how much it
  /// matters), until it has been said.
  StoryWeight? _beatPlaying;

  /// The game as the Story Director sees it right now.
  StoryMoment get _storyMoment => StoryMoment(
    enemies: targets.where((t) => !t.dead && t.kind.isBurger).length,
    cap: _targetCap,
    spawnPressure: (0.7 / math.max(0.2, _spawnInterval)).clamp(0.0, 1.0),
    shotHeat: _shotHeat,
    hazard: _hazardActive,
    special: _specialOnScreen,
    boss:
        _isBossOnScreen ||
        wavePart == WavePart.bossWarning ||
        state == GameState.boss,
    talking:
        !banter.idle ||
        voice.speaking ||
        _alvieLineT > 0 ||
        _pattyLineT > 0 ||
        linda.line != null,
    announcing:
        intercom.value != null ||
        _announceBusy > 0 ||
        postcard != null ||
        _cardIn != null,
    fever: isFever,
    waveLeft: Tuning.waveLength - waveClock,
  );

  /// Where the story is, for pacing (the line thins out) and for hats.
  StoryStage get _storyStage {
    final w = _wander;
    if (w != null && w.active) return w.stage;
    if (lindaShow) return StoryStage.payoff;
    final sc = alienScene;
    if (sc != null) return sc.stage;
    final b = _beatPlaying;
    if (b != null) {
      return b == StoryWeight.major ? StoryStage.payoff : StoryStage.buildup;
    }
    return StoryStage.none;
  }

  /// The story is on: nothing else special starts meanwhile.
  bool get _storyBusy {
    final w = _wander;
    return (w != null && w.active) || lindaShow;
  }

  /// Whatever reaches Patty while the player is meant to be watching splats
  /// on the counter instead of costing a hat (and for a moment after).
  bool get _storyGrace => realTime < _storyGraceUntil;

  /// Wave 1's story is due this shift: replace the corner cameo with it.
  void _openWaveOneStory() {
    _wander = null;
    if (!hasLayout) return;
    if (wave == 1 &&
        propField.location == Location.fastFoodRestaurant &&
        _storyUfoDue &&
        !_lindaUfoThisRun) {
      _wander = LindaWander(
        aliensKnown
            ? WanderPlan.encore(_sceneryRng, const [
                ...LindaEncounter.openers,
                ...LindaEncounter.mutters,
              ])
            : WanderPlan.first,
      );
      return;
    }
    linda.cameo(size.x);
  }

  void _updateWander(double dt) {
    final w = _wander;
    if (w == null || w.finished || !_inAction || !hasLayout) return;
    if (wave != 1 ||
        propField.location != Location.fastFoodRestaurant ||
        _ufoDemo != null) {
      _wander = null; // the shift moved on (it ends with the wave anyway)
      return;
    }
    final plan = w.plan;
    final frac = (linda.x / size.x).clamp(-0.2, 1.2);
    final across = plan.fromLeft ? frac : 1 - frac;
    final ufoOut = _ufo != null && _ufo!.variant == UfoVariant.linda;
    // She wandered off before her moment (she shouldn't): back she comes.
    if (w.active && w.phase.index < WanderPhase.ufo.index && !linda.visible) {
      linda.stroll(size.x, fromLeft: plan.fromLeft);
    }
    final cues = w.update(
      dt,
      _storyMoment,
      clock: waveClock,
      lindaX: across,
      launched: ufoOut || aliens != null || _lindaUfoThisRun,
      showing: lindaShow,
      stopCap: plan.fromLeft ? linda.fieldHi : 1 - linda.fieldLo,
    );
    // The aliens are up and walking off: the joke has landed, so the line
    // picks back up now (the next burger within a couple of seconds)
    // instead of waiting for them to clear the screen.
    if (!w.winding &&
        w.phase == WanderPhase.show &&
        aliens != null &&
        _aliensUpT >= Tuning.storyWindAfter) {
      w.winding = true;
      spawnTimer = math.min(spawnTimer, Tuning.storyResumeGap);
    }
    // Her line has to actually be seen: if something else clears it in its
    // first moments (a scene line taking the floor), she says it again.
    if (w.lineSaid && _wanderLineUp < Tuning.lindaLineSeen) {
      if (linda.line == plan.line) {
        _wanderLineUp += dt;
      } else {
        w.lineSaid = false;
      }
    }
    final ahead = plan.fromLeft ? 1 : -1;
    for (final c in cues) {
      switch (c) {
        case WanderCue.enter:
          linda.leave();
          linda.stroll(size.x, fromLeft: plan.fromLeft);
        case WanderCue.stop:
          linda
            ..mode = LindaMode.look
            ..modeT = 99;
        case WanderCue.lookLeft:
          linda.dir = -ahead; // a glance back the way she came...
        case WanderCue.lookRight:
          linda.dir = ahead; // ...and on ahead
        case WanderCue.say:
          // Her line, when nobody else has the floor. After a couple of
          // seconds' wait she stops waiting for a conversation to wrap up
          // and cuts in at its next gap (no bubble up, nothing playing).
          final pushy = w.sayWaited > Tuning.lindaLinePatience;
          if (linda.line == null &&
              !voice.speaking &&
              _alvieLineT <= 0 &&
              _pattyLineT <= 0 &&
              (pushy || banter.idle)) {
            linda
              ..line = plan.line
              ..lineT = 3.0;
            w.lineSaid = true;
            _wanderLineUp = 0;
          }
        case WanderCue.turn:
          linda.dir = -ahead;
        case WanderCue.walk:
          linda
            ..mode = LindaMode.walk
            ..modeT = 0;
        case WanderCue.chew:
          linda
            ..mode = LindaMode.chew
            ..modeT = 99;
        case WanderCue.hush:
          // Alvie's ears go up and he makes a small curious noise, with a
          // far-off hum: something's coming. The quiet that follows is a
          // beat, not dead air.
          _alvieStartled(0.4);
          sound.play(Sfx.alvieMeow, rate: 1.25, volume: 0.55);
          sound.play(Sfx.tractorBeam, rate: 0.6, volume: 0.22);
        case WanderCue.launch:
          linda.isCameo = false;
          if (_startUfo(lindaOnly: true)) {
            _rareKind = 1;
            _logStory('ufo');
          }
      }
    }
  }

  /// Linda is only ever taken in Wave 1, at the Drive-Thru.
  bool get _lindaUfoWave =>
      wave == 1 && propField.location == Location.fastFoodRestaurant;

  /// The UFO only ever visits the first level: the Drive-Thru, Waves 1-3.
  bool get _ufoCountry =>
      wave <= 3 && propField.location == Location.fastFoodRestaurant;

  /// Patty's speech bubble.
  String? pattySays;
  double _pattyLineT = 0;
  TextPainter? _pattyBubble;

  /// A "Meanwhile..." postcard between places, and how long it's been up.
  String? postcard;
  double _postcardT = 0;

  /// How long this postcard stays up, and its caption ("Meanwhile...").
  double _postcardLen = Tuning.postcardTime;
  String _postcardCaption = 'Meanwhile...';

  /// The beat between the last shot and an ending screen.
  Ending? _outroEnding;
  double _outroT = 0;
  bool get inOutro => _outroEnding != null;
  bool _lindaSucked = false;

  /// The three tiny aliens who fall out after the saucer takes Linda.
  AlienParade? aliens;

  /// "Watch this", 0..1: up while the story's saucer comes in and beams
  /// Linda up and the tiny aliens tumble out; the view leans toward it, the
  /// HUD softens and the dust slows, so the eye goes to the joke.
  double _storyFocus = 0;
  Offset _storyFocusAt = Offset.zero;
  double get storyFocus => _storyFocus;

  /// Seconds Linda's Wave 1 line has been up (see [_updateWander]).
  double _wanderLineUp = 0;

  /// Seconds the tiny aliens have all been on their feet.
  double _aliensUpT = 0;

  /// Where the joke is this frame, or null when nothing needs watching.
  Offset? get _storyFocusTarget {
    final u = _ufo;
    if (u != null &&
        u.variant == UfoVariant.linda &&
        (u.phase == UfoPhase.enter || u.phase == UfoPhase.beam)) {
      return Offset(u.x, (u.y + _lindaUfoGround) / 2);
    }
    final p = aliens;
    if (p != null && !p.allLanded && p.aliens.isNotEmpty) {
      var x = 0.0, y = 0.0;
      for (final a in p.aliens) {
        x += a.x;
        y += a.y;
      }
      return Offset(x / p.aliens.length, y / p.aliens.length);
    }
    return null;
  }

  void _updateStoryFocus(double dt) {
    final at = _storyFocusTarget;
    if (at != null) {
      _storyFocusAt = _storyFocus < 0.01
          ? at
          : Offset.lerp(_storyFocusAt, at, math.min(1, dt * 4))!;
    }
    final want = at != null ? 1.0 : 0.0;
    // Leans in over about half a second, eases back out a little slower.
    _storyFocus +=
        (want - _storyFocus) * math.min(1, dt * (at != null ? 3 : 2));
    if (_storyFocus < 0.002 && at == null) _storyFocus = 0;
  }

  /// The lean-in, as a zoom about [_storyFocusAt] (1 = none).
  double get _storyZoom =>
      1 + Tuning.storyFocusZoom * _storyFocus * MotionPrefs.scale;

  /// A touch on the screen, in the scene's own coordinates (the lean-in
  /// moves what's drawn, so taps follow it).
  Offset _toScene(Offset p) {
    final z = _storyZoom;
    if (z == 1) return p;
    return _storyFocusAt + (p - _storyFocusAt) / z;
  }

  /// Linda's UFO and its alien parade are on: the road goes quiet so the
  /// joke can be seen.
  bool get lindaShow =>
      (_ufo != null && _ufo!.variant == UfoVariant.linda) || aliens != null;

  /// Only one rare thing at a time: no UFO + vending + rare event pile-ups.
  bool _encounterBusy({String except = ''}) =>
      (except != 'vending' && _vendingShowing) ||
      (except != 'rare' && _rareKind != 0) ||
      _ufo != null ||
      aliens != null ||
      alienScene != null ||
      _storyBusy;

  /// The "UFO takes Linda" QA scene, when it's running.
  UfoLindaDemo? _ufoDemo;
  @visibleForTesting
  UfoLindaDemo? get ufoDemo => _ufoDemo;

  /// Tests only: start the scripted "UFO takes Linda" scene in this run.
  @visibleForTesting
  void debugStartUfoLindaDemo() => _ufoDemo = UfoLindaDemo();

  /// Puts Linda where the UFO can take her: on screen, on a regular visit
  /// (never the opening cameo), and not already abducted this run.
  void _stageLindaForUfo() {
    if (!linda.visible) {
      linda.wait = 0;
      linda.update(0.01, allowed: true, screenWidth: size.x);
    }
    linda.isCameo = false;
    linda.x = linda.x.clamp(
      size.x * math.max(0.2, linda.fieldLo),
      size.x * math.min(0.8, linda.fieldHi),
    );
    _lindaUfoThisRun = false;
  }

  void _updateUfoLindaDemo(double dt) {
    final d = _ufoDemo;
    if (d == null || d.finished || !_inAction || !hasLayout) return;
    d.t += dt;
    void step(UfoDemoPhase next, String what) {
      d.phase = next;
      d.note(what);
      debugPrint('ufo_linda: ${d.log.last}');
    }

    switch (d.phase) {
      case UfoDemoPhase.staging:
        // Replace the opening corner cameo (the UFO never takes a cameo)
        // with a regular visit: she strolls in from the left, slowly.
        linda.leave();
        _stageLindaForUfo();
        linda
          ..x = size.x * 0.30
          ..dir = 1
          ..mode = LindaMode.walk
          ..speed = 0.55;
        step(UfoDemoPhase.stroll, 'Linda strolls in');
      case UfoDemoPhase.stroll:
        if (d.t < UfoLindaDemo.complainAt) break;
        if (!linda.visible) _stageLindaForUfo();
        linda
          ..mode = LindaMode.look
          ..modeT = 8
          ..line = 'I AM NOT GETTING PAID ENOUGH FOR THIS.'
          ..lineT = 4;
        step(UfoDemoPhase.complain, 'Linda complains');
      case UfoDemoPhase.complain:
        if (d.t >= UfoLindaDemo.launchAt) {
          step(UfoDemoPhase.launching, 'launching the UFO');
        }
      case UfoDemoPhase.launching:
        final why = _lindaUfoBlocker;
        if (why == null && _startUfo(lindaOnly: true)) {
          _rareKind = 1;
          d.launchedAt = d.t;
          step(
            UfoDemoPhase.abduction,
            art.hasCustom('encounter_ufo')
                ? 'UFO launched'
                : 'UFO launched (encounter_ufo art missing: fallback saucer)',
          );
          break;
        }
        if (d.waitingOn(why ?? 'the UFO would not start')) {
          debugPrint('ufo_linda: ${d.log.last}');
        }
        if (d.t - UfoLindaDemo.launchAt > UfoLindaDemo.launchGrace) {
          step(UfoDemoPhase.failed, 'gave up: ${why ?? 'UFO did not start'}');
          banners.add(
            GameBanner(
              'UFO TEST STUCK',
              subtitle: why ?? 'the UFO did not start',
              size: 26,
              duration: 6,
              band: const Color(0xFF2A1A05),
            ),
          );
          break;
        }
        // Put the stage right; the next frame tries again.
        if (why != 'a UFO is already out') _stageLindaForUfo();
      case UfoDemoPhase.abduction:
        if (aliens != null) {
          step(UfoDemoPhase.aliens, 'tiny aliens are out');
        } else if (_ufo == null ||
            d.t - d.launchedAt! > UfoLindaDemo.aliensWithin) {
          step(UfoDemoPhase.failed, 'the UFO left with no tiny aliens');
        }
      case UfoDemoPhase.aliens:
        if (aliens == null && _ufo == null) {
          step(UfoDemoPhase.done, 'scene complete');
        }
      case UfoDemoPhase.done:
      case UfoDemoPhase.failed:
        break;
    }
  }

  /// Why the UFO can't take Linda right now, or null if it can.
  String? get _lindaUfoBlocker {
    if (!linda.visible) return 'Linda is off screen';
    if (linda.isCameo) return 'Linda is on her opening cameo';
    if (_lindaUfoThisRun) return 'the UFO already came for her this run';
    if (_ufo != null || aliens != null) return 'a UFO is already out';
    return null;
  }

  bool _startUfo({bool lindaOnly = false}) {
    final variant = lindaOnly
        ? UfoVariant.linda
        : UfoEncounter.pick(_rng, lindaVisible: false);
    double stopX;
    if (variant == UfoVariant.linda) {
      if (_lindaUfoBlocker != null) return false;
      stopX = linda.x;
      _lindaUfoGround = _lindaRect.bottom;
      _lindaUfoThisRun = true;
      linda
        ..mode = LindaMode.look
        ..modeT = 99
        ..speed = 0;
    } else {
      final ok = targets
          .where(
            (t) =>
                !t.dead &&
                t.kind == TargetKind.classic &&
                t.y > size.y * 0.2 &&
                t.y < size.y * 0.78 &&
                t.x > size.x * 0.15 &&
                t.x < size.x * 0.85,
          )
          .toList();
      if (ok.isEmpty) return false;
      _ufoVictim = ok[_rng.nextInt(ok.length)]
        ..freeze = 999; // held by the beam
      _ufoVictimY = _ufoVictim!.y;
      stopX = _ufoVictim!.x;
    }
    _lindaSucked = false;
    _ufo = UfoEncounter(
      variant: variant,
      fromLeft: stopX > size.x / 2,
      stopX: stopX,
      hoverY: _hudTop + size.y * 0.13,
      screenW: size.x,
      upsideDown: isFever,
    );
    sound.play(Sfx.ufo, volume: 0.7);
    _alvieStartled(0.6);
    return true;
  }

  void _updateUfo(double dt) {
    final u = _ufo;
    if (u == null) return;
    final wasTucked = u.lindaTucked;
    final entered = u.update(dt);
    if (u.variant == UfoVariant.linda) {
      final tucked = u.lindaTucked;
      // The big inhale, timed so its gulp lands as she goes in.
      if (!_lindaSucked && u.lindaUntilTucked <= Tuning.ufoSuckGulpAt) {
        _lindaSucked = true;
        sound.play(Sfx.ufoSuck, volume: 0.8);
      }
      if (wasTucked == 0 && tucked > 0) {
        // Something went wrong in there.
        sound.play(Sfx.ufoSputter, volume: 0.75);
        sound.play(Sfx.metalHit, volume: 0.4);
        haptics.warning();
      }
      if (aliens == null && tucked >= UfoEncounter.lindaTroubleTime) {
        _lindaTakenThisRun = true;
        _aliensLanded();
        aliens = AlienParade(
          hatchX: u.x,
          hatchY: _ufoHatchY,
          groundY: _lindaGroundY,
          screenW: size.x,
          height: _alienHeight,
          rng: _rng,
        );
      }
    }
    final v = _ufoVictim;
    if (u.beamOn && v != null && !v.dead) {
      // Drawn smoothly under the saucer; it kicks and struggles on the way
      // up (less as it gives up), with a slow tumble.
      final m = MotionPrefs.scale;
      final struggle = (1 - u.lift * 0.7) * m;
      v.x +=
          (u.x + math.sin(u.age * 9) * 6 * struggle - v.x) *
          math.min(1, dt * 3);
      final top = u.y + 30;
      v.y = _ufoVictimY + (top - _ufoVictimY) * u.lift;
      v.rotation =
          math.sin(u.age * 17) * 0.3 * struggle + u.lift * 0.6; // panicking
      if (_rng.nextDouble() < dt * 2) {
        popups.add(
          Popup(
            u.variant == UfoVariant.refuses ? 'NOPE!' : '!!',
            v.x + 20,
            v.y - 26,
            size: 14,
            color: const Color(0xFFB8FF9A),
          ),
        );
      }
    }
    if (entered == UfoPhase.beam) {
      sound.play(Sfx.tractorBeam, volume: 0.7);
      _lindaFound(
        'event.ufo',
        'FIRST CONTACT',
        'Something is abducting the menu.',
      );
      if (u.upsideDown) {
        _lindaFound(
          'event.ufo.fever',
          'UNIDENTIFIED FRYING OBJECT',
          'Upside down. In a fever dream.',
        );
      }
      if (u.variant == UfoVariant.linda) {
        _lindaFound('event.ufo.linda', 'UDDER SPACE', 'They took Linda.');
        linda
          ..line = "PUT ME DOWN. I HAVE A THREE O'CLOCK."
          ..lineT = 2.4;
      } else if (u.variant != UfoVariant.abduct) {
        _lindaFound(
          'event.ufo.variant',
          'TAKE ME TO YOUR MANAGER',
          'That burger did NOT cooperate.',
        );
      }
      if (u.variant != UfoVariant.linda) {
        alvieSay(AlvieMoment.ufo, force: true);
      }
      if (linda.visible &&
          u.variant != UfoVariant.linda &&
          _rng.nextDouble() < 0.5) {
        linda
          ..line = "I DIDN'T SEE ANYTHING."
          ..lineT = 2;
      }
    }
    if (entered == UfoPhase.leave) {
      if (v != null && !v.dead) {
        if (u.takesVictim) {
          v.kill(DeathStyle.fade); // beamed up: no points, no penalty
          popups.add(
            Popup(
              'BEAMED UP.',
              u.x,
              u.y + 50,
              size: 15,
              font: GameText.deadpan,
            ),
          );
        } else {
          v
            ..freeze = 0
            ..rotation = 0;
          popups.add(
            Popup(
              'IT REFUSED.',
              v.x,
              v.y - 30,
              size: 15,
              font: GameText.deadpan,
            ),
          );
        }
      }
      if (u.variant == UfoVariant.linda) {
        linda.abduct(); // she's inside; she'll be back, eventually
        alvieSayLine('Well, there goes accounting.');
        // His voice says it (see _updateVoices); without one, a flat meow.
        if (VoiceDirector.takesFor(
          Speaker.alvie,
          'Well, there goes accounting.',
        ).isEmpty) {
          sound.play(Sfx.alvieMeow, rate: 0.85, volume: 0.8);
        }
      }
    }
    if (u.done) {
      _ufo = null;
      _ufoVictim = null;
      _rareKind = 0;
      _rareWait = 150 + _rng.nextDouble() * 450;
    }
  }

  /// The saucer's drawn size.
  ({double w, double h}) get _ufoSize {
    final w = math.min(size.x * 0.42, 220.0);
    if (!art.hasCustom('encounter_ufo')) return (w: w, h: w * 0.5);
    final img = art['encounter_ufo'];
    return (w: w, h: w * img.height / img.width);
  }

  /// The hatch under the saucer's dome: where the beam starts, and the line
  /// Linda disappears through.
  double get _ufoHatchY => (_ufo?.y ?? 0) + _ufoSize.h * 0.4;

  /// Linda is being taken (the beam is on her).
  bool get _lindaBeamed =>
      _ufo != null && _ufo!.variant == UfoVariant.linda && _ufo!.beamOn;

  /// Linda rising from where she stood until her hooves pass the hatch.
  double get _lindaUfoLift {
    if (!_lindaBeamed) return 0;
    return _ufo!.lift * math.max(0.0, _lindaUfoGround - _ufoHatchY + 6);
  }

  /// A big cow squeezes to fit the hatch as she nears it.
  double get _lindaUfoScale {
    if (!_lindaBeamed) return 1;
    final l = _ufo!.lift;
    return 1 - 0.55 * l * l;
  }

  void _drawUfo(Canvas canvas) {
    final u = _ufo;
    if (u == null) return;
    final (:w, :h) = _ufoSize;
    final c = Offset(u.x, u.y);
    if (u.beam > 0.01) {
      final groundAt = u.variant == UfoVariant.linda
          ? _lindaUfoGround
          : (_ufoVictim != null ? _ufoVictimY + 30 : u.y + 200);
      final top = _ufoHatchY - h * 0.1;
      // The beam extends from the saucer as it warms up, eased out.
      final k = 1 - math.pow(1 - u.beam, 3).toDouble();
      final flick =
          u.beam *
          (data.reducedFlashing ? 1.0 : (0.88 + 0.12 * math.sin(u.age * 8)));
      final topW = w * 0.18, botW = w * 0.55;
      final beam = Path()
        ..moveTo(c.dx - topW / 2, top)
        ..lineTo(c.dx + topW / 2, top)
        ..lineTo(c.dx + botW / 2, top + (groundAt - top) * k)
        ..lineTo(c.dx - botW / 2, top + (groundAt - top) * k)
        ..close();
      canvas.drawPath(
        beam,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, top), Offset(0, groundAt), [
            Color.fromRGBO(160, 255, 140, 0.55 * flick),
            Color.fromRGBO(120, 240, 120, 0.18 * flick),
          ]),
      );
      // The beam pools on the ground it reaches.
      if (_effectsTier > 0 && k > 0.6) {
        LightPool.glow(
          canvas,
          Offset(c.dx, groundAt),
          botW * 0.75,
          const Color(0xFF9CFF8A),
          0.28 * flick * (k - 0.6) / 0.4,
          squash: 0.3,
        );
      }
      // Rising rings inside the beam.
      for (var i = 0; i < 4; i++) {
        final t = ((u.age * 0.8 + i / 4) % 1);
        final y = groundAt - (groundAt - top) * t;
        final bw = topW + (botW - topW) * (1 - t);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(c.dx, y), width: bw * 0.8, height: 8),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = Color.fromRGBO(220, 255, 210, 0.5 * (1 - t) * flick),
        );
      }
    }
    canvas.save();
    canvas.translate(c.dx, c.dy);
    if (u.upsideDown) canvas.rotate(math.pi);
    // Banks into its motion, plus a gentle hover sway.
    canvas.rotate(
      u.bank * (u.upsideDown ? -1 : 1) +
          math.sin(u.age * 1.8) * 0.04 * MotionPrefs.scale,
    );
    // Once Linda is in, it gulps, then shakes like something went wrong
    // inside (Reduced Motion keeps a gentle version).
    final tucked = u.lindaTucked;
    final m = MotionPrefs.scale;
    if (tucked > 0 && tucked < 0.3) {
      final g = math.sin(tucked / 0.3 * math.pi) * m;
      canvas.scale(1 + 0.07 * g, 1 - 0.09 * g);
    } else if (tucked >= 0.3 && tucked < UfoEncounter.lindaTroubleTime + 0.4) {
      final k = 1 - (tucked - 0.3) / (UfoEncounter.lindaTroubleTime + 0.1);
      final e = math.max(0.0, k) * math.max(m, 0.25);
      canvas.translate(
        math.sin(tucked * 61) * 4 * e,
        math.cos(tucked * 47) * 2.5 * e,
      );
      canvas.rotate(math.sin(tucked * 38) * 0.07 * e);
    }
    if (art.hasCustom('encounter_ufo')) {
      _drawImage(
        canvas,
        art['encounter_ufo'],
        Rect.fromCenter(center: Offset.zero, width: w, height: h),
      );
    } else {
      drawFallbackSaucer(canvas, w, h);
    }
    // Blinking rim lights.
    if (!data.reducedFlashing) {
      for (var i = 0; i < 5; i++) {
        final on = ((u.age * 4).floor() + i) % 3 == 0;
        if (!on) continue;
        final lx = -w * 0.36 + i * w * 0.18;
        canvas.drawCircle(
          Offset(lx, h * 0.05),
          w * 0.03,
          Paint()
            ..color = const Color(0xCC9AF6FF)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
      }
    }
    canvas.restore();
  }

  double _rareWait = 150;
  double _rareAge = 0;
  int _rareKind = 0; // 1 UFO, 2 funeral, 3 golden bun
  Offset get _rareCenter => Offset(
    size.x * (-0.15 + _rareAge / 8 * 1.3),
    size.y *
        (_rareKind == 1
            ? 0.29
            : _rareKind == 2
            ? 0.68
            : 0.43),
  );
  void _updateRare(double dt) {
    if (!_inAction || gameOverCountdown != null) return;
    // One already under way always plays out, whatever started it.
    if (_rareKind == 1) {
      _updateUfo(dt);
      return;
    }
    if (_rareKind != 0) {
      _rareAge += dt;
      if (_rareAge >= 8) {
        _rareKind = 0;
        _rareWait = 150 + _rng.nextDouble() * 450;
      }
      return;
    }
    // Run one never starts a new one, nor does anything while the story
    // has the floor.
    if (_firstShift || _storyBusy) return;
    _rareWait -= dt;
    if (_rareWait > 0 || wavePart != WavePart.regular) return;
    _rareAge = 0;
    // Never on top of another encounter. While Linda is out, the only
    // thing that can happen is (very rarely) the UFO trying to take her.
    if (_vendingShowing) {
      _rareWait = 15;
      return;
    }
    if (linda.visible) {
      if (_demoRareKind == null &&
          !_lindaUfoThisRun &&
          _lindaUfoWave &&
          art.hasCustom('encounter_ufo') &&
          _rng.nextDouble() < 0.08 &&
          _startUfo(lindaOnly: true)) {
        _rareKind = 1;
      } else {
        _rareWait = 20;
      }
      return;
    }
    // A sight is for a quiet moment: not on top of a hazard, a special or
    // the last event's breather.
    if (_demoRareKind == null && !_eventCalm) {
      _rareWait = 5;
      return;
    }
    // The UFO only shows up once its art exists.
    // The UFO only flies over the first level, and not again once it has
    // dropped its passengers.
    final kinds = [
      if (art.hasCustom('encounter_ufo') &&
          (_ufoCountry || _demoRareKind == 1) &&
          !_lindaUfoThisRun)
        1,
      3,
      4,
      5,
      6,
    ];
    _rareKind = _demoRareKind ?? kinds[_rng.nextInt(kinds.length)];
    if (_rareKind == 1) {
      if (!_startUfo()) {
        _rareKind = 0;
        _rareWait = 6; // no good burger to take yet: try again shortly
      }
    } else if (_rareKind == 3) {
      data.save.discover('event.golden_bun');
    } else if (_rareKind == 4) {
      final quitting = targets
          .where((t) => !t.dead && t.kind == TargetKind.classic)
          .take(3)
          .toList();
      for (final t in quitting) {
        t.kill(DeathStyle.fade);
      }
      data.save.discover('event.walkout');
      _announce('EMPLOYEE WALKOUT', 'The burgers are taking their breaks.');
    } else if (_rareKind == 5) {
      data.save.discover('event.snitch');
      _announce('BURGER SNITCH', 'Tap to hear what management is hiding.');
    } else {
      data.save.discover('event.witness');
      _announce('WITNESS PROTECTION', 'Definitely not a cheeseburger.');
    }
  }

  bool _tapRareWitness(Offset p) {
    if (!_inAction ||
        (_rareKind != 5 && _rareKind != 6) ||
        (p - _rareCenter).distance > 32) {
      return false;
    }
    final snitch = _rareKind == 5;
    sound.play(Sfx.documentFound);
    data.save.discover(snitch ? 'document.snitch' : 'event.witness_found');
    _addScore(50, 25, p);
    _announce(
      snitch ? 'CLASSIFIED TESTIMONY' : 'COVER BLOWN',
      snitch
          ? 'Management ordered the extra pickles.'
          : 'The mustache fooled nobody.',
    );
    _rareKind = 0;
    _rareWait = 150 + _rng.nextDouble() * 450;
    haptics.success();
    return true;
  }

  bool _hitGoldenBun(Offset p) {
    if (_rareKind != 3 || !_inAction || (p - _rareCenter).distance > 32) {
      return false;
    }
    _rareKind = 0;
    _rareWait = 300 + _rng.nextDouble() * 450;
    data.save.discover('event.golden_bun_caught');
    sound.play(Sfx.kaChing);
    _addScore(250, 100, p);
    _announce(
      'GOLDEN BUN!',
      '${baseGold(100)} base Greasy Gold. Accounting is furious.',
    );
    haptics.success();
    return true;
  }

  void _drawRare(Canvas canvas) {
    if (_rareKind == 0) return;
    final c = _rareCenter;
    final gold = Paint()..color = const Color(0xFFFFCC4D);
    if (_rareKind == 1) {
      _drawUfo(canvas);
    } else if (_rareKind == 2) {
      for (final dx in [-38.0, 38.0]) {
        _drawImage(
          canvas,
          art['slider_mini'],
          Rect.fromCenter(center: c.translate(dx, 13), width: 30, height: 30),
        );
      }
      canvas.drawRect(
        Rect.fromCenter(center: c, width: 85, height: 5),
        Paint()..color = const Color(0xFF704629),
      );
      _drawImage(
        canvas,
        art['burger_classic'],
        Rect.fromCenter(center: c.translate(0, -16), width: 40, height: 40),
      );
    } else if (_rareKind == 3) {
      canvas.drawCircle(c, 30, Paint()..color = const Color(0x55FFCC4D));
      _drawImage(
        canvas,
        art['burger_classic'],
        Rect.fromCenter(center: c, width: 52, height: 52),
        tint: const Color(0xFFFFD34D),
      );
      canvas.drawCircle(c.translate(21, -21), 4, gold);
    } else {
      final count = _rareKind == 4 ? 3 : 1;
      for (var i = 0; i < count; i++) {
        final pos = c.translate((i - (count - 1) / 2) * 34, 0);
        _drawImage(
          canvas,
          art[TargetSprites.of(TargetKind.classic).normal],
          Rect.fromCenter(center: pos, width: 42, height: 42),
        );
        _drawRareProp(canvas, pos);
      }
    }
  }

  /// Props on rare-event burgers: an ON BREAK sign (walkout), a "psst..."
  /// bubble (the snitch), shades and a fake mustache (witness protection).
  void _drawRareProp(Canvas canvas, Offset pos) {
    final ink = Paint()..color = const Color(0xFF241812);
    switch (_rareKind) {
      case 4:
        final stick = Paint()
          ..color = const Color(0xFF8A5A2E)
          ..strokeWidth = 2.5;
        canvas.drawLine(pos.translate(14, -4), pos.translate(14, -30), stick);
        final sign = Rect.fromCenter(
          center: pos.translate(14, -38),
          width: 40,
          height: 16,
        );
        canvas.drawRect(sign, Paint()..color = const Color(0xFFF4EBD8));
        canvas.drawRect(
          sign,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = const Color(0xFF241812),
        );
        GameText.draw(
          canvas,
          'ON BREAK',
          sign.center,
          size: 7.5,
          color: const Color(0xFFB3160F),
        );
      case 5:
        final box = Rect.fromCenter(
          center: pos.translate(18, -34),
          width: 40,
          height: 18,
        );
        final paint = Paint()..color = const Color(0xF2FAF0D7);
        canvas.drawRRect(
          RRect.fromRectAndRadius(box, const Radius.circular(8)),
          paint,
        );
        canvas.drawPath(
          Path()
            ..moveTo(box.left + 6, box.bottom - 1)
            ..lineTo(box.left + 14, box.bottom - 1)
            ..lineTo(pos.dx + 4, pos.dy - 16)
            ..close(),
          paint,
        );
        GameText.draw(
          canvas,
          'psst...',
          box.center,
          size: 9,
          font: GameText.deadpan,
          color: const Color(0xFF241812),
        );
      case 6:
        // Sunglasses
        for (final dx in [-6.5, 6.5]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: pos.translate(dx, 1),
                width: 11,
                height: 7,
              ),
              const Radius.circular(3),
            ),
            ink,
          );
        }
        canvas.drawLine(
          pos.translate(-1, 0),
          pos.translate(1, 0),
          ink..strokeWidth = 1.5,
        );
        // A very convincing mustache
        final m = Path()
          ..moveTo(pos.dx, pos.dy + 7)
          ..quadraticBezierTo(pos.dx - 6, pos.dy + 4, pos.dx - 11, pos.dy + 9)
          ..quadraticBezierTo(pos.dx - 5, pos.dy + 12, pos.dx, pos.dy + 9)
          ..quadraticBezierTo(pos.dx + 5, pos.dy + 12, pos.dx + 11, pos.dy + 9)
          ..quadraticBezierTo(pos.dx + 6, pos.dy + 4, pos.dx, pos.dy + 7)
          ..close();
        canvas.drawPath(m, Paint()..color = const Color(0xFF241812));
    }
  }

  // ------------------------------------------------------------------
  // Linda from Accounting (rare, harmless secret character; see linda.dart)
  // ------------------------------------------------------------------

  final LindaEncounter linda = LindaEncounter();
  double _lindaStep = 0;
  double _lindaChew = 0;
  TextPainter? _lindaBubble;
  String? _lindaBubbleFor;

  /// Linda only roams during real fighting: never in menus, pauses, the
  /// tutorial or endings (her timer holds there).
  bool get _lindaAllowed =>
      _inAction &&
      (!_firstShift ||
          (linda.visible && linda.isCameo) ||
          (_wander?.active ?? false) ||
          // Run one gets Linda back for the story's abduction.
          (_storyUfoDue && _lindaUfoWave && !_lindaUfoThisRun)) &&
      gameOverCountdown == null &&
      state != GameState.tutorial;

  /// Run one: burgers, one salad and a death receipt. Nothing else yet.
  bool get _firstShift =>
      _demoFirstShift || (!data.firstShiftDone && _demoScene.isEmpty);

  /// The demo/QA scene running, if any (compiled in, or a playtest link).
  String _demoScene = const String.fromEnvironment('YP_DEMO');
  bool _demoFirstShift = false;

  /// A demo or QA scene is running (store captures skip the web tap gate).
  bool get demoRunning => _demoScene.isNotEmpty && _demoScene != 'url';

  /// Run one gets exactly one salad, delivered on purpose.
  bool _firstSaladSent = false;

  double get _lindaW => math.min(size.x * 0.17, 80);

  /// The back of the field, where Linda (and the aliens) stand.
  double get _lindaGroundY => horizonY + (groundY - horizonY) * 0.22;

  /// Ridiculously tiny: about a quarter of Linda's height.
  double get _alienHeight => _lindaW * 0.42;

  /// Where she stands right now (her tap area follows this).
  Rect get _lindaRect {
    final w = _lindaW;
    final h = art.hasCustom(_lindaAsset)
        ? w * art[_lindaAsset].height / art[_lindaAsset].width
        : w * 1.6;
    final feet =
        horizonY + (groundY - horizonY) * 0.22 + _lindaFloat - _lindaUfoLift;
    return Rect.fromLTWH(linda.x - w / 2, feet - h, w, h);
  }

  bool get _lindaFever => feverRemaining > 0;
  double get _lindaFloat => _lindaFever ? -30 + math.sin(realTime * 2) * 10 : 0;

  bool get _lindaAntennaArt =>
      linda.antenna &&
      !_lindaFever &&
      !linda.sunglasses &&
      art.hasCustom('encounter_linda_antenna');

  String get _lindaAsset => _lindaFever
      ? 'encounter_linda_fever'
      : (linda.sunglasses ? 'encounter_linda_sunglasses' : 'encounter_linda');

  void _updateLinda(double dt) {
    final entered = linda.update(
      dt,
      allowed: _lindaAllowed && !_encounterBusy(),
      screenWidth: size.x,
      bossFight: state == GameState.boss,
    );
    if (!linda.visible) {
      // The ranch lead brings her back sooner than usual.
      if (_ranchLead && linda.wait > 25) linda.wait = 25;
      // So does the story, while there's still time at the Drive-Thru.
      if (_storyUfoDue &&
          _wander == null &&
          _lindaUfoWave &&
          !_lindaUfoThisRun &&
          linda.wait > 4) {
        linda.wait = 4;
      }
      return;
    }
    // Once she's said her piece (a cameo counts, after her opener), the
    // story gives her a few seconds, then the UFO comes. Re-armed if it
    // couldn't.
    if (_storyUfoIn == null &&
        _wander == null &&
        (!linda.isCameo || linda.age > 6) &&
        _storyUfoDue &&
        _lindaUfoWave &&
        !_lindaUfoThisRun &&
        alienScene == null) {
      _storyUfoIn = 2.5 + _rng.nextDouble() * 1.5;
    }
    if (entered && _ranchLead) {
      _ranchLead = false;
      linda
        ..sunglasses =
            false // she's on official business
        ..accounting = true
        ..ranchFolder = true
        ..line = 'HAS ANYONE SEEN 400 GALLONS OF RANCH?'
        ..lineT = 3.2;
    }
    if (entered) {
      _lindaFound(
        'event.linda',
        'MOO MIND YOUR BUSINESS',
        'You spotted Linda from Accounting.',
      );
      if (linda.sunglasses) {
        _lindaFound(
          'event.linda.sunglasses',
          'WITNESS PROTECTION',
          'Linda, in disguise. Allegedly.',
        );
      }
      if (_rng.nextDouble() < 0.3) alvieSay(AlvieMoment.linda, force: true);
    }
    if (_lindaFever) {
      _lindaFound(
        'event.linda.fever',
        'UDDERLY SUSPICIOUS',
        'Gravity is optional for Linda.',
      );
    }
    if (!_lindaAllowed) return;
    // Soft hoofsteps and chewing (only with recorded audio: no beeps).
    if (linda.mode == LindaMode.walk) {
      _lindaStep -= dt;
      if (_lindaStep <= 0) {
        _lindaStep = 0.55;
        if (sound.hasRecorded(Sfx.hoofstep)) {
          sound.play(Sfx.hoofstep, volume: 0.25);
        }
      }
    } else if (linda.mode == LindaMode.chew) {
      _lindaChew -= dt;
      if (_lindaChew <= 0) {
        _lindaChew = 1.1;
        if (sound.hasRecorded(Sfx.chew)) sound.play(Sfx.chew, volume: 0.35);
      }
    }
  }

  /// A first-time discovery with its achievement banner.
  void _lindaFound(String key, String title, String subtitle) {
    if (!data.save.discover(key)) return;
    sound.play(Sfx.achievement);
    haptics.success();
    _announce('ACHIEVEMENT: $title', subtitle, news: true);
  }

  bool _tapLinda(Offset p) {
    if (!_lindaAllowed || !linda.visible) return false;
    if (!_lindaRect.inflate(6).contains(p)) return false;
    if (_targetAt(p) != null) return false; // never blocks a real shot
    final t = linda.tap();
    haptics.tap();
    // Her voice answers (see _updateVoices); a line without one gets a moo.
    if (voice.speaking ||
        VoiceDirector.takesFor(Speaker.linda, t.line).isEmpty) {
      sound.play(
        t.annoyed ? Sfx.lindaMooAnnoyed : Sfx.lindaMoo,
        volume: 0.8,
        rate: rand(0.9, 1.1),
      );
    }
    if (t.tenTaps) {
      _lindaFound(
        'event.linda.ten_taps',
        'BEEF WITH THE SUPPLIER',
        'Ten taps. Still no answers.',
      );
      _leakDocument(); // she cracks, a little
    }
    if (t.folder) _leakDocument();
    return true; // a tap on Linda is never a shot, a miss or a combo break
  }

  /// The first ranch wiped off the lens puts Linda on the case.
  bool _ranchLead = false;

  /// Tests only: as if the player just wiped their first ranch.
  @visibleForTesting
  void debugRanchLead() => _ranchLead = true;

  /// Tests only: the UFO comes for Linda now (if she's out and able).
  @visibleForTesting
  bool debugLindaUfo() {
    if (!_startUfo(lindaOnly: true)) return false;
    _rareKind = 1;
    return true;
  }

  /// Linda "accidentally" drops a classified document.
  void _leakDocument() {
    final found = data.save.handbookDiscoveries;
    final doc =
        linda.ranchFolder && !found.contains(LindaDocument.missingRanch.key)
        ? LindaDocument.missingRanch
        : LindaDocument.next(found);
    if (doc == null || !data.save.discover(doc.key)) return;
    sound.play(Sfx.documentFound);
    haptics.success();
    if (doc == LindaDocument.extraPickles) {
      _lindaFound(
        'award.creative_accounting',
        'CREATIVE ACCOUNTING',
        doc.title,
      );
      _checkOutfits(); // Accounting Accomplice
    } else {
      _announce(
        'CLASSIFIED: ${doc.title.toUpperCase()}',
        doc.blurb,
        news: true,
      );
    }
  }

  void _drawLinda(Canvas canvas) {
    if (!linda.visible) return;
    final r = _lindaRect;
    final hasArt = art.hasCustom(_lindaAsset);
    final m = MotionPrefs.scale;
    final pace = linda.speed * linda.speed * (3 - 2 * linda.speed);
    if (!_lindaFever && !_lindaBeamed) {
      _contactShadow(canvas, Offset(r.center.dx, r.bottom - 2), r.width * 0.8);
    }
    canvas.save();
    // Going up into the saucer: nothing of her shows above the hatch, so
    // she slides inside instead of floating in front of it.
    if (_lindaBeamed) {
      canvas.clipRect(Rect.fromLTRB(0, _ufoHatchY, size.x, size.y));
    }
    canvas.translate(r.center.dx, r.bottom);
    final shrink = _lindaUfoScale;
    if (shrink < 1) {
      canvas.translate(0, -r.height / 2);
      canvas.scale(shrink);
      canvas.translate(0, r.height / 2);
    }
    var sx = linda.dir < 0 ? -1.0 : 1.0; // art faces right
    // Walking: the bob and roll come from the distance she's covered, so
    // they slow down with her and stop when she stops.
    var dy = -CowGait.bob(linda.distance, pace) * m;
    var rot = CowGait.roll(linda.distance, pace) * m;
    // Breathing, always (slow and relaxed: she is not impressed).
    final lindaBreath =
        math.sin(realTime * 1.6 + 0.18 * math.sin(realTime * 0.43)) * 0.006 * m;
    var sy = 1 + lindaBreath;
    sx *= 1 - lindaBreath * 0.35;
    if (linda.graze > 0.01) {
      // Grazing: head dips toward the grass (eased in and out), then a slow
      // cud-chewing rhythm of two chews per *chew* sound (~1.8 chews/s),
      // with the sideways grind cows actually do.
      final g = linda.graze;
      final beat = (realTime / 0.55) % 1.0;
      final chew = math.pow(math.sin(math.pi * beat), 2).toDouble();
      sy += chew * 0.006 * m * g;
      rot += 0.035 * (linda.dir < 0 ? -1 : 1) * g * m;
      rot += math.sin(realTime * math.pi * 2 / 1.1) * 0.006 * m * g;
    }
    // Head turn toward the player: a slight lean and swell, eased in.
    sx *= 1 + 0.05 * linda.look;
    sy *= 1 + 0.05 * linda.look;
    rot += -0.03 * linda.look * (linda.dir < 0 ? -1 : 1);
    if (linda.mode == LindaMode.look &&
        linda.taps >= LindaEncounter.annoyedFrom) {
      // Seething: a sharp snort-and-toss every ~0.9 s, not a buzz.
      final huff = (realTime / 0.9) % 1.0;
      final toss = huff < 0.18 ? math.sin(math.pi * huff / 0.18) : 0.0;
      rot -= toss * 0.03 * (linda.dir < 0 ? -1 : 1) * m;
      sy += toss * 0.012 * m;
    }
    if (_lindaFever) rot = math.sin(realTime * 1.5) * 0.12; // floating
    canvas.translate(0, dy);
    canvas.rotate(rot);
    canvas.scale(sx, sy);
    if (hasArt) {
      // Real walk frames, if supplied, are used in time with her legs.
      var name = _lindaAsset;
      if (_lindaAntennaArt) {
        // Back from the saucer with a souvenir, arms crossed. She will not
        // be discussing it.
        name = 'encounter_linda_antenna';
      } else if (!_lindaFever && linda.sunglasses) {
        if (pace > 0.15 && _lindaWalkFrames) {
          name =
              'encounter_linda_sunglasses_walk_'
              '${CowGait.frame(linda.distance) + 1}';
        }
      } else if (!_lindaFever) {
        if (pace > 0.15 && _lindaWalkFrames) {
          name = 'encounter_linda_walk_${CowGait.frame(linda.distance) + 1}';
        } else if (linda.graze > 0.6 &&
            art.hasCustom('encounter_linda_graze')) {
          name = 'encounter_linda_graze'; // optional head-down pose
        } else if (_lindaBlink.closed &&
            art.hasCustom('encounter_linda_blink')) {
          name = 'encounter_linda_blink';
        }
      }
      // Same width as her usual art; the antenna art is a bit taller (the
      // antennae poke up above her hat).
      final img = art[name];
      final h = name == 'encounter_linda_antenna'
          ? r.height * img.height / art['encounter_linda'].height
          : r.height;
      _drawImage(canvas, img, Rect.fromLTWH(-r.width / 2, -h, r.width, h));
    } else {
      _drawLindaFallback(canvas, r.width);
    }
    if (linda.antenna && !_lindaFever && !_lindaAntennaArt) {
      // A souvenir from the saucer. She will not be discussing it.
      final base = Offset(r.width * 0.15, -r.height * 0.975);
      final sway = math.sin(realTime * 3.1) * 0.18 * MotionPrefs.scale;
      final tip =
          base +
          Offset(
            math.sin(sway) * r.height * 0.11,
            -math.cos(sway) * r.height * 0.11,
          );
      final ink = Paint()
        ..color = const Color(0xFF1E2A14)
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round;
      final stalk = Paint()
        ..color = const Color(0xFF7DB86A)
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(base, tip, ink);
      canvas.drawLine(base, tip, stalk);
      final ball = r.width * 0.055;
      canvas.drawCircle(
        tip,
        ball + 1.2,
        Paint()..color = const Color(0xFF1E2A14),
      );
      canvas.drawCircle(tip, ball, Paint()..color = const Color(0xFF8FCB78));
      canvas.drawCircle(
        tip.translate(-ball * 0.3, -ball * 0.3),
        ball * 0.35,
        Paint()..color = const Color(0xCCE6FFD8),
      );
    }
    if (afterHours && !_lindaFever && !_lindaBeamed) {
      // After hours: two glow sticks clutched in her crossed arms (she is
      // not having fun), and the antennae glow.
      final sway = math.sin(realTime * 1.3) * 0.05 * MotionPrefs.scale;
      final hand = Offset(r.width * 0.06, -r.height * 0.5);
      _glowStick(
        canvas,
        hand,
        -0.55 + sway,
        r.height * 0.2,
        const Color(0xFFFF6BD9),
      );
      _glowStick(
        canvas,
        hand + Offset(r.width * 0.05, 0),
        0.4 - sway,
        r.height * 0.2,
        const Color(0xFF5FF4FF),
      );
      if (_lindaAntennaArt) {
        final ah =
            r.height *
            art['encounter_linda_antenna'].height /
            art['encounter_linda'].height;
        for (final fx in const [-0.05, 0.3]) {
          _glowBead(
            canvas,
            Offset(r.width * fx, -ah * 0.972),
            r.width * 0.05,
            const Color(0xFFB6FF7A),
          );
        }
      }
    }
    if (linda.accounting && !linda.folderTaken && !_lindaFever) {
      // A confidential folder tucked under her arm.
      final f = Rect.fromLTWH(
        -r.width * 0.05,
        -r.height * 0.62,
        r.width * 0.42,
        r.height * 0.2,
      );
      canvas.save();
      canvas.translate(f.center.dx, f.center.dy);
      canvas.rotate(-0.2);
      final rr = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: f.width, height: f.height),
        const Radius.circular(2),
      );
      canvas.drawRRect(rr, Paint()..color = const Color(0xFFE8C77A));
      canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFF5A3A14),
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: f.width * 0.8,
          height: f.height * 0.22,
        ),
        Paint()..color = const Color(0xFFB3160F),
      );
      canvas.restore();
    }
    canvas.restore();
    if (linda.mode == LindaMode.chew &&
        !_lindaFever &&
        (realTime % 1.1) < 0.5) {
      GameText.draw(
        canvas,
        '*chew*',
        Offset(r.center.dx, r.top - 6),
        size: 11,
        font: GameText.deadpan,
        color: const Color(0xCCFFFFFF),
      );
    }
    _drawLindaBubble(canvas, r);
  }

  void _drawLindaBubble(Canvas canvas, Rect r) {
    final line = linda.line;
    if (line == null) return;
    if (_lindaBubbleFor != line) {
      _lindaBubbleFor = line;
      _lindaBubble = TextPainter(
        text: TextSpan(
          text: line,
          style: const TextStyle(
            fontFamily: 'Rye',
            fontSize: Tuning.bubbleFontSize - 1.5, // Rye runs wide
            color: Color(0xFF2B1A0E),
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: Tuning.bubbleMaxWidth);
    }
    final tp = _lindaBubble!;
    final a = linda.lineT.clamp(0.0, 0.25) / 0.25;
    final w = tp.width + 14, h = tp.height + 10;
    final left = (r.center.dx - w / 2).clamp(6.0, size.x - w - 6);
    final box = Rect.fromLTWH(left, r.top - h - 14, w, h);
    final paint = Paint()..color = Color.fromRGBO(250, 240, 215, 0.95 * a);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(8)),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(r.center.dx - 6, box.bottom)
        ..lineTo(r.center.dx + 6, box.bottom)
        ..lineTo(r.center.dx, r.top - 2)
        ..close(),
      paint,
    );
    canvas.saveLayer(
      box.inflate(2),
      Paint()..color = Color.fromRGBO(0, 0, 0, a),
    );
    tp.paint(canvas, box.topLeft + const Offset(7, 5));
    canvas.restore();
  }

  /// Only used if her sprite ever fails to load.
  void _drawLindaFallback(Canvas canvas, double w) {
    final s = w / 60;
    canvas.save();
    canvas.scale(s);
    final ink = Paint()..color = const Color(0xFF33251E);
    final white = Paint()..color = const Color(0xFFFFEBD2);
    canvas.drawOval(const Rect.fromLTWH(-24, -62, 48, 56), ink);
    canvas.drawOval(const Rect.fromLTWH(-22, -60, 44, 52), white);
    canvas.drawOval(const Rect.fromLTWH(-14, -82, 28, 24), white);
    canvas.drawOval(
      const Rect.fromLTWH(-9, -70, 18, 10),
      Paint()..color = const Color(0xFFE99C91),
    );
    for (final x in [-14.0, 8.0]) {
      canvas.drawRect(Rect.fromLTWH(x, -8, 6, 8), ink);
    }
    canvas.restore();
  }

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
  static const ovDaily = 'daily';
  static const ovSecret = 'secret';
  static const ovShiftModifiers = 'shiftModifiers';
  static const ovChapters = 'chapters';

  // 5-star polish pack
  bool lowBatteryOutlaw = false;
  double _goldAccum = 0;

  /// Burger hits this run that only landed thanks to the weapon's aim bonus.
  int aimSaves = 0;
  double _aimSaveShownAt = -9;

  /// Career rank when this run started (for the promotion announcement).
  String _rankAtStart = '';
  int _alviePets = 0;
  double _lastAlviePet = -10;
  double _alvieBounce = 0;
  bool alvieCool = false; // tiny sunglasses
  int _livesAtFeverStart = 0;
  double? _ratePromptIn;

  /// Asks the platform for its review sheet. Replaceable in tests.
  @visibleForTesting
  static Future<void> Function() storeReview = _systemReview;

  static Future<void> _systemReview() async {
    final review = InAppReview.instance;
    if (await review.isAvailable()) await review.requestReview();
  }

  /// Short messages for the title screen (where game banners would be hidden behind the menu).
  final ValueNotifier<String?> toast = ValueNotifier<String?>(null);
  double _toastTimer = 0;

  /// The wave whose boss ends the story ("Justice Was Served").
  static const finalWave = 10;

  /// True when the victory overlay was opened from Settings ("Replay Ending").
  bool victoryReplay = false;

  /// Night Shift: the separate survival mode (Waves 11+ at the original
  /// three places, 2x gold). Chosen from the title screen or the ending.
  bool nightRun = false;
  bool get nightShift => nightRun && wave > finalWave;

  /// The extended story: Chapters 5-10, Waves 11-30 (see [Chapter]).
  bool get storyExpansion => !nightRun && wave > finalWave;

  /// The last story wave (the Final Pickle).
  static const storyFinale = Chapter.finaleWave;

  /// Corporate's boss, then the twist (Linda Was Corporate).
  static const twistWave = Chapter.twistWave;

  /// The story chapter this wave belongs to (null in Night Shift).
  Chapter? get chapter => nightRun ? null : Chapter.forWave(math.max(1, wave));

  /// 0-based: how far into its chapter an expansion wave is.
  int get _chapterStep => storyExpansion ? Chapter.waveInChapter(wave) : 0;

  /// The pace step (interval and speed) of an expansion wave: 0, 1, 2 at
  /// each place; the Mothership's five waves ease off again when zero
  /// gravity starts (Tuning.mothershipPace).
  int get _paceStep {
    if (!storyExpansion) return 0;
    return Chapter.forWave(wave) == Chapter.mothership
        ? Tuning.mothershipPace[_chapterStep]
        : _chapterStep;
  }

  /// Aboard the Mothership (the secret final chapter).
  bool get _aboard => storyExpansion && Chapter.forWave(wave).isSecret;

  /// Zero gravity is on (the Mothership, from Wave 28).
  bool get _zeroG => _aboard && _chapterStep >= 2;

  /// The Final Pickle broke out of its tank (Wave 30, from its warning).
  bool _breached = false;
  double _storyHold = 0; // boss warning held for a story exchange

  /// The chapter the last run ended in, for RETRY CHAPTER (null after a
  /// Night Shift run).
  Chapter? lastChapter;

  /// Whether the last run was Night Shift (the receipt offers it again).
  bool lastRunNight = false;

  /// The After-Hours Special: the fair's last wave, after closing time,
  /// lit by its own neon. Only the look changes: same pace, same rules.
  bool get afterHours =>
      wave == Tuning.afterHoursWave &&
      !nightShift &&
      propField.location == Location.countyFair &&
      art.hasCustom('bg_fair_night');

  GameState state = GameState.boot;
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
  final List<Debris> _debrisPool = [];

  void _recycleDebris(Debris d) {
    d.onBounce = null;
    if (_debrisPool.length < 200) _debrisPool.add(d);
  }

  Debris _obtainDebris(
    ui.Image image,
    double x,
    double y,
    double size, {
    Color? tint,
    required double speedMin,
    required double speedMax,
    double? life,
    double angleMin = 0.1 * math.pi,
    double angleMax = 0.9 * math.pi,
    double? bounceY,
    void Function(double x, double y)? onBounce,
  }) {
    if (_debrisPool.isEmpty) {
      return Debris(
        image,
        x,
        y,
        size,
        tint: tint,
        speedMin: speedMin,
        speedMax: speedMax,
        life: life,
        angleMin: angleMin,
        angleMax: angleMax,
        bounceY: bounceY,
        onBounce: onBounce,
      );
    }
    return _debrisPool.removeLast()..reset(
      image,
      x,
      y,
      size,
      tint: tint,
      speedMin: speedMin,
      speedMax: speedMax,
      life: life,
      angleMin: angleMin,
      angleMax: angleMax,
      bounceY: bounceY,
      onBounce: onBounce,
    );
  }

  final List<Splat> splats = [];
  final List<Splat> _splatPool = [];

  void _recycleSplat(Splat splat) {
    if (_splatPool.length < 64) _splatPool.add(splat);
  }

  final List<Popup> popups = [];
  final List<Popup> _popupsPool = [];
  void _recyclePopup(Popup effect) {
    if (_popupsPool.length < 96) _popupsPool.add(effect);
  }

  /// A popup centred on [x] is nudged in so none of it runs off the
  /// screen's edge (a "PETTY CRIT!" by the left edge used to be cut off).
  double _keepOnScreen(String text, double x, double fontSize, String font) {
    if (size.x <= 0) return x;
    const margin = 8.0;
    final half =
        GameText.measure(text, size: fontSize, font: font) / 2 + margin;
    if (half * 2 >= size.x) return size.x / 2;
    return x.clamp(half, size.x - half);
  }

  Popup _obtainPopup(
    String text,
    double x,
    double y, {
    Color color = const Color(0xFFFFFFFF),
    double size = 24,
    String font = GameText.western,
  }) {
    x = _keepOnScreen(text, x, size, font);
    if (_popupsPool.isEmpty) {
      return Popup(text, x, y, color: color, size: size, font: font);
    }
    return _popupsPool.removeLast()
      ..reset(text, x, y, color: color, size: size, font: font);
  }

  final List<GameBanner> banners = [];
  final List<Tracer> tracers = [];
  final List<Tracer> _tracersPool = [];
  void _recycleTracer(Tracer effect) {
    if (_tracersPool.length < 32) _tracersPool.add(effect);
  }

  Tracer _obtainTracer(
    Offset from,
    Offset to,
    Color color,
    double width, {
    double sag = 0,
    double life = 0.09,
  }) {
    if (_tracersPool.isEmpty) {
      return Tracer(from, to, color, width, sag: sag, life: life);
    }
    return _tracersPool.removeLast()
      ..reset(from, to, color, width, sag: sag, life: life);
  }

  final List<MuzzleFlash> flashes = [];
  final List<MuzzleFlash> _flashesPool = [];
  void _recycleMuzzleFlash(MuzzleFlash effect) {
    if (_flashesPool.length < 32) _flashesPool.add(effect);
  }

  MuzzleFlash _obtainMuzzleFlash(
    ui.Image image,
    Offset at,
    double size,
    Color color,
  ) {
    if (_flashesPool.isEmpty) return MuzzleFlash(image, at, size, color);
    return _flashesPool.removeLast()..reset(image, at, size, color);
  }

  final List<RanchGlob> ranchGlobs = [];
  final List<Smudge> smudges = [];
  final List<Dust> dust = [];

  // Time
  double realTime = 0;
  double timeScale = 1;
  Offset _shakeOffset = Offset.zero;
  double vignette = 0;
  double _lastCloseCall = -100;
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

  /// How the fatal hit happened, for the one-line death on the receipt.
  bool _diedBlind = false, _diedGreedy = false;
  String? _lastThrown;
  double lastShotTime = -1;
  Offset? _bufferedShot;
  Target? _bufferedTarget;
  double _bufferedShotAt = 0;
  static const double _shotBufferWindow = 0.045;
  double shootPose = 0;
  double highNoonRemaining = 0;
  double _nextHighNoonAt = 0;
  double feverRemaining = 0;
  double feverBg = 0;
  bool get isHighNoon => highNoonRemaining > 0;

  /// A short High-Noon-style breath with no scoring: slow time, warm sepia,
  /// letterbox, silence. Used for the beats that matter (the quiet before a
  /// boss, the end of a wave, the first salad) instead of a banner.
  double _breathT = 0;
  double _breathScale = 0.45;
  void _breath(double seconds, {double scale = 0.45}) {
    if (isFever || gameOverCountdown != null) return;
    _breathT = math.max(_breathT, seconds);
    _breathScale = scale;
  }

  bool get isFever => feverRemaining > 0;
  int get multiplier => isFever ? Tuning.feverMultiplier : (isHighNoon ? 2 : 1);

  // Boss waves
  Target? boss;
  Target? customer;
  int customerThrowsLeft = 0;
  bool _customerWound = false;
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
  double _clogStartedAt = 0;
  double _sputterTimer = 0;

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

  /// Speed multiplier for burgers spawned now: Supersize is faster; the
  /// Fever Dream is slow-motion (a reward, not a wall).
  double get pace =>
      (supersized ? Tuning.supersizePace : 1) *
      (isFever ? Tuning.feverPace : 1);

  // Juice + guardrails
  double _trauma = 0, _rhythm = 0;
  double _aim = 0, _aimTarget = 0;

  // ---- Patty's animation ----
  /// 0 = idle pose, 1 = shooting pose; crossfades instead of popping.
  double _poseBlend = 0;

  /// Gun-arm kick: snaps back on a shot and settles (no hard stop).
  final Spring _pattyKick = Spring(stiffness: 520, damping: 24);
  late final Blinker _pattyBlink = Blinker(_rng.nextDouble);

  // ---- Alvie's animation: reactions are event-driven, not loops ----
  /// Startled jump (explosions, the boss, the UFO, a lost hat).
  final Spring _alvieStartle = Spring(stiffness: 260, damping: 11);

  /// A big cat stretch after a wave is cleared (seconds left).
  double _alvieStretch = 0;

  /// Leans a hair toward where the action is (-1 left .. 1 right).
  double _alvieLook = 0;
  double _lastShotX = 0;
  double _alvieGlance = 0, _alvieGlanceT = 3;
  late final Blinker _alvieBlink = Blinker(_rng.nextDouble);
  late final Blinker _lindaBlink = Blinker(_rng.nextDouble);

  /// The walk cycle only switches on when all four frames loaded.
  bool get _lindaWalkFrames => [
    for (final pose in [
      'encounter_linda_walk',
      'encounter_linda_sunglasses_walk',
    ])
      for (var i = 1; i <= 4; i++) '${pose}_$i',
  ].every(art.hasCustom);

  /// The chair's rock: two unrelated rhythms, so it drifts like someone
  /// idly rocking rather than a metronome. Stays within -1..1.
  double _alvieRock(bool asleep) {
    final t = realTime;
    return asleep
        ? math.sin(t * 1.2) * 0.8 + math.sin(t * 0.47 + 1.3) * 0.2
        : math.sin(t * 2.6) * 0.7 + math.sin(t * 1.07 + 0.6) * 0.3;
  }

  void _alvieStartled([double strength = 1]) {
    _alvieStartle.impulse(-28 * strength * (0.5 + 0.5 * MotionPrefs.scale));
    _alvieParts.startle(strength);
  }

  /// His tail and ears, which move on their own (see CatTailEars).
  late final CatTailEars _alvieParts = CatTailEars(() => rand(0, 1));

  /// The layered Alvie (body + tail + ears + brim), only if all of it loaded.
  bool get _alvieLayered => [
    'sidekick_alvie_body',
    'sidekick_alvie_tail',
    'sidekick_alvie_ear_left',
    'sidekick_alvie_ear_right',
    'sidekick_alvie_brim',
  ].every(art.hasCustom);

  CatMood get _alvieMood {
    if (state == GameState.boss) return CatMood.nervous;
    if (_inRun && !isFever && realTime - lastShotTime > 6) {
      return CatMood.asleep;
    }
    if (_alvieUnimpressed > 0) return CatMood.annoyed;
    if (isFever || _alvieSlowBlink > 0) return CatMood.happy;
    return CatMood.calm;
  }

  double _lastHazard = -100;
  Offset? _pendingTapAt;
  double _pendingTapTime = 0, _pendingTapTravel = 0;
  final Stopwatch _gestureClock = Stopwatch()..start();
  int? _activePointer;

  void pointerCancel({int? pointer}) {
    if (pointer != null && pointer != _activePointer) return;
    _activePointer = null;
    _pendingTapAt = null;
    _pendingTapTravel = 0;
    _bufferedShot = null;
    _bufferedTarget = null;
  }

  int saladsThisWave = 0;
  bool _demoAutoFire = false; // demo mode only (store screenshots)
  bool _demoFx = false; // demo mode only (photosensitivity QA)
  bool _demoSoak = false; // demo: hands-free full playthrough (QA)

  // Test bot skill (average by default).
  (double, double) _botReact = (0.25, 0.45);
  (double, double) _botGap = (0.2, 0.34);
  (double, double) _botMissPx = (40, 80); // how far off a flat miss lands
  double _botMiss = 0.15, _botGreed = 0.04;

  /// The 'human' profile (a real person on a phone, not a fast bot): busy
  /// screens and on-screen text slow the eye, the thumb has to travel
  /// (Fitts's law), the hand trails a moving target by [_botLag] seconds,
  /// and clearing a clog or ranch takes [_botHazardHands] seconds.
  bool _botRealistic = false;
  double _botLag = 0, _botHazardHands = 1.5;
  Offset _botThumb = Offset.zero;
  final Map<Target, (Offset, double)> _botSeen = {};
  double _lastFrozenPopup = -1;

  /// Kill-cam: slow-motion zoom on the final blow to a boss (the clip moment).
  double _killCam = 0;
  Offset _killCamAt = Offset.zero;
  static const _killCamLength = 1.6;
  double flashWhite = 0;

  /// The latest boss kill-cam frame this run, as a branded PNG to share.
  final ValueNotifier<Uint8List?> killCamPng = ValueNotifier<Uint8List?>(null);

  /// Bumped on every new run, so late callbacks can't touch the next one.
  int _runSerial = 0;

  Future<void> _captureKillCam() async {
    final run = _runSerial;
    try {
      final w = size.x, h = size.y;
      const s = 2.0;
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.scale(s);
      render(c);
      _brandKillCam(c, w, h);
      final picture = rec.endRecording();
      final img = await picture.toImage((w * s).round(), (h * s).round());
      picture.dispose();
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose(); // GPU memory: one snapshot per boss kill adds up
      if (bytes != null && run == _runSerial) {
        killCamPng.value = bytes.buffer.asUint8List();
      }
    } catch (_) {
      // A missed snapshot never interrupts the game.
    }
  }

  /// Turns a raw frame into a share-ready card.
  void _brandKillCam(Canvas c, double w, double h) {
    final band = Rect.fromLTWH(0, h - 92, w, 92);
    c.drawRect(
      band,
      Paint()
        ..shader = ui.Gradient.linear(band.topCenter, band.bottomCenter, const [
          Color(0x00120804),
          Color(0xF0120804),
        ]),
    );
    GameText.draw(
      c,
      'YEEHAW PATTY',
      Offset(w / 2, h - 52),
      size: 30,
      color: const Color(0xFFFFCC4D),
    );
    GameText.draw(
      c,
      'BOSS DOWN · WAVE $wave · SCORE $score',
      Offset(w / 2, h - 22),
      size: 13,
      font: GameText.deadpan,
    );
    final tag = Rect.fromLTWH(12, _hudTop + 96, 92, 24);
    c.drawRRect(
      RRect.fromRectAndRadius(tag, const Radius.circular(4)),
      Paint()..color = const Color(0xE6B3160F),
    );
    GameText.draw(
      c,
      '● KILL-CAM',
      tag.center,
      size: 12,
      font: GameText.deadpan,
    );
  }

  // Performance overlay for device testing: --dart-define=YP_PERF=true
  static const showPerf = bool.fromEnvironment('YP_PERF');
  final List<double> _frameTimes = [];
  double _perfFps = 0, _perfWorstMs = 0, _perfAvgMs = 0;
  double _perfTimer = 0;
  int _effectsTier = 2;
  double _qualityTime = 0;
  int _qualityFrames = 0;
  int _slowWindows = 0, _fastWindows = 0;
  int get _debrisBudget =>
      (const [80, 140, 200][_effectsTier] * (_busyScreen ? 0.6 : 1)).round();

  /// A demanding moment: late waves with a crowd, a boss, or a hazard. The
  /// confetti, floating text and chatter step back so the targets read.
  bool get _busyScreen =>
      _inAction &&
      (wave >= Tuning.busyFromWave &&
              targets.where((t) => !t.dead && t.kind.isBurger).length >= 4 ||
          _isBossOnScreen ||
          _hazardActive);

  void _adaptEffects(double dt) {
    if (!_inAction || !dt.isFinite || dt <= 0 || dt > 0.25) return;
    _qualityTime += dt;
    _qualityFrames++;
    if (_qualityTime < 2) return;
    final fps = _qualityFrames / _qualityTime;
    _qualityTime = 0;
    _qualityFrames = 0;
    _slowWindows = fps < 45 ? _slowWindows + 1 : 0;
    _fastWindows = fps >= 57 ? _fastWindows + 1 : 0;
    if (_slowWindows >= 2 && _effectsTier > 0) {
      _effectsTier--;
      _slowWindows = 0;
    } else if (_fastWindows >= 5 && _effectsTier < 2) {
      _effectsTier++;
      _fastWindows = 0;
    }
  }

  void _trackPerf(double dt) {
    _frameTimes.add(dt);
    _perfTimer += dt;
    if (_perfTimer < 0.5) return;
    final n = _frameTimes.length;
    final sum = _frameTimes.fold(0.0, (a, b) => a + b);
    _perfFps = n / sum;
    _perfAvgMs = sum / n * 1000;
    _perfWorstMs = _frameTimes.reduce(math.max) * 1000;
    _frameTimes.clear();
    _perfTimer = 0;
  }

  void _drawPerf(Canvas canvas) {
    final color = _perfWorstMs > 33
        ? const Color(0xFFFF5040)
        : (_perfWorstMs > 20
              ? const Color(0xFFFFCC4D)
              : const Color(0xFF7CFF8A));
    final text =
        '${_perfFps.toStringAsFixed(0)} FPS  avg ${_perfAvgMs.toStringAsFixed(1)}ms  '
        'worst ${_perfWorstMs.toStringAsFixed(0)}ms  '
        'obj ${targets.length}/${debris.length}/${popups.length} Q$_effectsTier';
    final r = Rect.fromLTWH(8, size.y - safeArea.bottom - 26, 300, 20);
    canvas.drawRect(r, Paint()..color = const Color(0xAA000000));
    GameText.draw(
      canvas,
      text,
      r.topLeft + const Offset(6, 4),
      size: 11,
      color: color,
      font: GameText.deadpan,
      anchor: TextAnchor.topLeft,
    );
  }

  static const _webPlaytest = bool.fromEnvironment('YP_LINDA_PLAYTEST');
  int? _demoRareKind; // demo: force one rare event

  // ------------------------------------------------------------------
  // Human-like test bot (YP_DEMO=humanbot): plays fair, can lose, and logs
  // where it dies so difficulty can be judged with data.
  // ------------------------------------------------------------------
  bool _demoHuman = false;
  double _simSpeed = 1; // demo only: run the simulation faster
  double _botReadyAt = 0;
  Target? _botAim;
  double _botAimSince = 0;
  double _runStartedAt = 0;
  int _botRuns = 0;
  final List<String> _botHits = []; // 'w4:miniSlider' etc.

  // ---- Balance-simulation harness (tests only; never set in the app) ----
  bool _botHarness = false;

  /// Every hat lost in harness runs, with the situation it happened in.
  final List<Map<String, Object>> debugLifeLog = [];

  /// Waves where Wave 10 was cleared (the run then continues into Night
  /// Shift, so Night Shift survival is measured too).
  final List<int> debugClears = [];

  double _lastHitAge = -1;

  /// Tests only: the human-like bot plays, synchronously and without
  /// timers, so a test can simulate many runs quickly.
  @visibleForTesting
  void debugBot(String skill) {
    _demoHuman = true;
    _botHarness = true;
    switch (skill) {
      // Calibrated profiles: reaction to a new target, gap between taps,
      // flat-miss rate, and the share of salads they greedily shoot.
      case 'beginner':
        _botReact = (0.35, 0.6);
        _botGap = (0.3, 0.45);
        _botMissPx = (50, 90);
        _botMiss = 0.25;
        _botGreed = 0.10;
      case 'human':
        // Measured mobile norms: ~0.25 s simple reaction, but finding and
        // choosing a target among others on a phone takes 0.45-0.75 s;
        // follow-up taps 0.3-0.45 s apart; ~0.12 s visuomotor lag.
        _botRealistic = true;
        _botReact = (0.45, 0.75);
        _botGap = (0.3, 0.45);
        _botMissPx = (40, 80);
        _botMiss = 0.12;
        _botGreed = 0.06;
        _botLag = 0.12;
        _botHazardHands = 2.5;
      case 'skilled':
        _botReact = (0.15, 0.25);
        _botGap = (0.14, 0.22);
        _botMissPx = (30, 60);
        _botMiss = 0.06;
        _botGreed = 0.01;
      default:
        _botReact = (0.25, 0.45);
        _botGap = (0.2, 0.34);
        _botMissPx = (40, 80);
        _botMiss = 0.15;
        _botGreed = 0.04;
    }
  }

  @visibleForTesting
  List<String> get debugBotHits => List.of(_botHits);

  /// Tests only: jump the current run to [w] (e.g. 11 for Night Shift).
  @visibleForTesting
  /// Target speed and spawn interval right now (tests and QA).
  double get debugSpeed => _speed;
  double get debugSpawnInterval => _spawnInterval;
  double get debugWarmUp => _warmUp;

  void debugStartAtWave(int w) {
    targets.clear();
    _beginWave(w);
  }

  void _updateHumanBot() {
    if (!_inAction || gameOverCountdown != null) return;
    // Thumbs aren't instant: shake ~1.5 s after a clog, wipe ranch ~2 s.
    if (clogged && realTime - _lastHazard > _botHazardHands) _unclog();
    if (ranchGlobs.isNotEmpty &&
        realTime - _lastHazard > _botHazardHands + 0.5) {
      ranchGlobs.clear();
      smudges.clear();
    }
    if (realTime < _botReadyAt) return;
    const avoid = {
      TargetKind.salad,
      TargetKind.customer,
      TargetKind.iceCreamMachine,
    };
    final candidates = targets.where((t) {
      if (t.dead || t.y < size.y * 0.1 || t.x < 0 || t.x > size.x) return false;
      if (identical(t, _ufoVictim)) return false;
      if (t.kind == TargetKind.salad) {
        // One decision per salad (its random phase), not a reroll each frame.
        return t.gaitPhase < _botGreed; // greedy
      }
      return !avoid.contains(t.kind);
    }).toList();
    if (candidates.isEmpty) {
      _botAim = null;
      return;
    }
    // Most urgent first: the unplug switch, then whatever is closest to Patty.
    candidates.sort((a, b) {
      int pri(Target t) => t.kind == TargetKind.unplugSwitch ? 0 : 1;
      final c = pri(a).compareTo(pri(b));
      return c != 0 ? c : b.y.compareTo(a.y);
    });
    var pick = candidates.first;
    // A person finishes the shot they're lining up rather than jumping to
    // each new arrival (unless the switch is to the unplug switch).
    final held = _botAim;
    if (_botRealistic &&
        held != null &&
        pick.kind != TargetKind.unplugSwitch &&
        candidates.any((t) => identical(t, held)) &&
        realTime - _botAimSince < 2.5) {
      pick = held;
    }
    if (_botRealistic) {
      // Where each target was a moment ago: the hand chases that.
      _botSeen.removeWhere((t, _) => t.dead || !targets.contains(t));
      for (final t in candidates) {
        _botSeen.putIfAbsent(t, () => (Offset(t.x, t.y), realTime));
      }
    }
    if (!identical(pick, _botAim)) {
      // Noticing a new target takes a human 0.25-0.45 s.
      _botAim = pick;
      _botAimSince = realTime;
      var react = rand(_botReact.$1, _botReact.$2);
      if (_botRealistic) {
        // Visual search: every live thing beyond three costs a glance, and
        // text on screen (banners, the intercom, a speech bubble) pulls
        // the eye away for a moment.
        final busy = targets.where((t) => !t.dead).length;
        react += 0.04 * math.max(0, busy - 3);
        if (banners.isNotEmpty ||
            intercom.value != null ||
            alvieSays.value != null) {
          react += 0.15;
        }
        // The thumb travels (Fitts's law, touch constants).
        final d = (Offset(pick.x, pick.y) - _botThumb).distance;
        react += 0.08 + 0.1 * math.log(1 + d / (pick.radius * 2)) / math.ln2;
      }
      _botReadyAt = realTime + react;
      return;
    }
    // Aim: usually close, sometimes a flat miss (~15%).
    final miss = _rng.nextDouble() < _botMiss;
    final spread = miss
        ? rand(_botMissPx.$1, _botMissPx.$2)
        : rand(0, pick.radius * 0.55);
    final a = rand(0, math.pi * 2);
    // Humans aim at what they see (including the Fever-Dream swirl).
    var seen = Offset(pick.x + pick.swirlX, pick.y + pick.swirlY);
    if (_botRealistic) {
      // The hand lands where the target was [_botLag] seconds ago.
      final prev = _botSeen[pick];
      if (prev != null && realTime > prev.$2) {
        final v = (Offset(pick.x, pick.y) - prev.$1) / (realTime - prev.$2);
        seen -= v * _botLag;
      }
      _botSeen[pick] = (Offset(pick.x, pick.y), realTime);
      _botThumb = seen;
    }
    _fire(seen + Offset(math.cos(a) * spread, math.sin(a) * spread));
    // Tap rhythm depends on skill (about 3-6 taps a second).
    _botReadyAt = realTime + rand(_botGap.$1, _botGap.$2);
    if (realTime - _botAimSince > 3) _botAim = null; // re-evaluate
  }

  // Living scenery
  final List<Stain> stains = [];

  /// What broken props leave on the ground for a while.
  final List<Rubble> rubble = [];
  final List<Scrap> scraps = [];
  final List<HatFlight> hatFlights = [];
  final List<Offset> _dustQueue = [];

  // Alvie's commentary
  final AlvieDialogue alvie = AlvieDialogue(cooldown: Tuning.alvieLineCooldown);
  final ValueNotifier<String?> alvieSays = ValueNotifier<String?>(null);
  double _alvieLineT = 0;
  TextPainter? _alvieBubble;

  /// Seconds since Alvie's bubble went up, for its pop-in.
  double _alvieBubbleAge = 99;
  bool _spareHatUsed = false;
  double? _spareHatIn;

  // Shift modifiers (locked in when a run starts)
  Set<ShiftModifier> runModifiers = {};

  /// Hats given back for winning boss fights this run (Casual and Classic).
  int hatsRefilled = 0;

  /// This wave's boss was shot down (not just walked into Patty).
  bool _bossBeaten = false;

  /// Settings > Difficulty, locked in when a run starts.
  Difficulty difficulty = Difficulty.classic;
  Difficulty get _diff => difficulty;
  int maxLives = Tuning.startingLives;
  bool _mod(ShiftModifier m) => runModifiers.contains(m);

  // Interactive roadside props
  final PropField propField = PropField();
  final List<(Prop, double)> _chainQueue = [];
  int _chain = 0;

  // Burger mechanics
  final List<Target> _spawnQueue = []; // targets born mid-update (mini sliders)

  /// [_moveTargets] is walking [targets]: anything born now (a tutorial
  /// burger's do-over) waits in [_spawnQueue].
  bool _movingTargets = false;
  void _addTarget(Target t) => (_movingTargets ? _spawnQueue : targets).add(t);
  final Set<int> _stampedesThatHit = {};
  int _nextGroup = 1;

  // Secret endings
  Ending ending = Ending.justice;
  int alviePetsThisRun = 0;
  bool lostALife = false;
  bool traitor = false;
  double _windTimer = 6;
  double _boardRattle = 0;
  double _alvieEmoteTimer = 0;
  double _shotGap = 1;

  // Time-of-day sky (High Noon -> Golden Hour -> Sunset -> Night Shift)
  double _skyBright = 0.16, _skyR = 1, _skyG = 1, _skyB = 1, _skyNight = 0;

  /// The drive-thru intercom: one crackling story line per wave (shown by IntercomBanner).
  final ValueNotifier<String?> intercom = ValueNotifier<String?>(null);
  double _intercomTimer = 0;

  /// The intercom panel's bottom edge on screen, reported by IntercomBanner
  /// while a line is up (null when hidden or not yet laid out).
  double? intercomBottom;

  /// The 10-wave story: one escalating afternoon standoff over pickles.
  static const storyLines = {
    1: "Ma'am, you're holding up the line. Just pick 'em off.",
    2: "Okay, we're throwing the dollar menu at you now.",
    3: "Fine. You want fresh beef? Meet the Manager's Special.",
    4: 'Deploy the ranch packets. Blind her.',
    5: 'EXCUSE ME, I HAVE SOCCER PRACTICE IN TEN MINUTES!',
    // Plants the pickle mystery a first shift never sees paid off (Chapter 8).
    6: 'Kitchen, lock the pickle room. She is NOT getting in there.',
    7: 'Corporate is watching. Do not let her get a refund.',
    8: 'Alvie has betrayed us. Repeat: the cat is helping her.',
    9: 'I CALLED CORPORATE AND THEY PUT ME ON HOLD!',
    10: 'Empty the freezer. Give her everything.',
  };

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
  int pettyCrits = 0;
  int bestStreak = 0;

  /// Local hour of day, for the title screen's time-of-day flavor.
  /// Overridable for tests and demo screenshots.
  int Function() clockHour = () => DateTime.now().hour;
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

  /// How far the first load has got, 0..1 (pictures, then sounds).
  final ValueNotifier<double> loadProgress = ValueNotifier(0);

  @override
  Future<void> onLoad() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assetList = manifest.listAssets();
    void art2bar() => loadProgress.value = art.progress.value * 0.85;
    art.progress.addListener(art2bar);
    await art.load(images, assetList);
    art.progress.removeListener(art2bar);
    await sound.init(data, assetList);
    loadProgress.value = 1;
    Haptics.instance.data = data;
    _layout();
    _setLocation(Location.fastFoodRestaurant);
    for (var i = 0; i < 26; i++) {
      dust.add(Dust(screen, near: i < 4));
    }
    sound.startMusic();
    _enter(data.hasSeenIntro ? GameState.title : GameState.intro);
    const hour = int.fromEnvironment('YP_HOUR', defaultValue: -1);
    if (hour >= 0) {
      clockHour = () => hour; // demo screenshots of the title flavor
    }
    // WEB PLAYTEST ONLY (this branch): playtest.html opens ?encounter=<scene>.
    // The define is never passed to store builds (release-builds guard).
    const compiledDemo = String.fromEnvironment('YP_DEMO');
    final demo = compiledDemo == 'url'
        ? (Uri.base.queryParameters['demo'] ?? '')
        : (compiledDemo.isNotEmpty || !_webPlaytest
              ? compiledDemo
              : (Uri.base.queryParameters['encounter'] ?? ''));
    if (demo.isNotEmpty) _runDemo(demo);
  }

  void _demoStory(String kind, int n) {
    final c = kind == 'wave' ? Chapter.forWave(n) : Chapter.byNumber(n);
    if (c == null || n < 1 || n > Chapter.finaleWave) return;
    data.reachChapter(c);
    startChapter(c);
    final w = switch (kind) {
      'wave' => n,
      'boss' => c.endWave,
      _ => c.startWave,
    };
    if (w != c.startWave) debugStartAtWave(w);
  }

  /// Demo mode for screenshots / App Store previews:
  ///   flutter run --dart-define=YP_DEMO=victory   (or night, gamble, customer, machine, fever, receipt)
  /// Does nothing in normal builds.
  @visibleForTesting
  void debugRunDemo(String demo) => _runDemo(demo);

  void _runDemo(String demo) {
    _demoScene = demo;
    data.markIntroSeen();
    data.markTutorialComplete();
    _enter(GameState.title);
    // Playtest links for the story: ?demo=chapter_7 (a chapter from its
    // postcard), ?demo=wave_28 (any story wave), ?demo=boss_6 (straight to
    // a chapter's boss wave).
    final story = RegExp(r'^(chapter|wave|boss)_(\d+)$').firstMatch(demo);
    if (story != null) {
      _demoStory(story.group(1)!, int.parse(story.group(2)!));
      return;
    }
    switch (demo) {
      case 'title':
        return;
      // The title painting, a stage at a time: the opening (as on launch),
      // the menu, PULL UP TO THE WINDOW into Wave 1, and Wave 1 itself.
      case 'opening':
        return;
      case 'menu':
        finishReveal();
        return;
      case 'pullup':
        finishReveal();
        Future<void>.delayed(const Duration(milliseconds: 1500), pullUp);
        return;
      case 'first_wave':
        finishReveal();
        startRun();
        return;
      case 'wreck_gas':
      case 'wreck_fair':
        // Hits every prop in turn, to check how each one breaks.
        startRun();
        _beginWave(demo == 'wreck_gas' ? 4 : 7);
        intercom.value = null;
        banners.clear();
        spawnTimer = 999;
        _demoSoak = true;
        Future<void>.delayed(const Duration(seconds: 3), _demoWreckStep);
        return;
      case 'sight_desert':
      case 'sight_gas':
      case 'sight_fair':
        // Living scenery: a quiet wave in each location with one of its rare
        // sights crossing a few seconds in (?n=2 for the next one along).
        startRun();
        _beginWave(switch (demo) {
          'sight_gas' => 4,
          'sight_fair' => 7,
          _ => 2,
        });
        intercom.value = null;
        banners.clear();
        _demoSoak = true;
        _demoAutoFire = true;
        _sightIn = 3;
        final skip = int.tryParse(Uri.base.queryParameters['n'] ?? '') ?? 1;
        if (skip > 1) {
          final first = Sight.values.firstWhere(
            (s) => s.location == propField.location,
          );
          data.save.discover('sight.${first.name}');
        }
        return;
      case 'ufo':
      case 'ufo_linda':
      case 'vending':
      case 'location_gas':
      case 'location_fair':
        startRun();
        final w = switch (demo) {
          'location_gas' => 4,
          'location_fair' => 7,
          // QA encounters run in Wave 1; no Night Shift unlock required.
          'ufo_linda' => 1,
          _ => 2,
        };
        _beginWave(w);
        intercom.value = null;
        banners.clear();
        if (demo == 'vending') {
          _vendingTokens = 3;
          waveClock = 8;
        } else if (demo == 'ufo') {
          _rareWait = 2;
          _demoRareKind = 1;
          _demoSoak = true; // invincible, so the whole abduction plays out
          for (var i = 0; i < 3; i++) {
            _spawn(TargetKind.classic);
          }
        } else if (demo == 'ufo_linda') {
          // Self-contained visual test, played as a fixed script on the game
          // clock (see _updateUfoLindaDemo). Normal runs' rare-event odds are
          // untouched.
          _demoSoak = true;
          spawnTimer = 999;
          _rareWait = 999;
          _vendingTokens = 0;
          _ufoDemo = UfoLindaDemo();
        } else {
          _demoAutoFire = true; // show the location with some action
        }
        return;
      case 'aliens_gas':
      case 'aliens_fair':
      case 'ending_curtain':
      case 'after_hours':
        // The aliens' story after the UFO: they've landed (as if the
        // Drive-Thru chapter already happened), and the shift moves on.
        _aliensLanded();
        startRun();
        _beginWave(switch (demo) {
          'aliens_gas' => 4,
          'aliens_fair' => 8,
          'after_hours' => Tuning.afterHoursWave,
          _ => finalWave,
        });
        intercom.value = null;
        _intercomTimer = 0;
        if (demo != 'after_hours') banners.clear(); // its sign stays up
        _demoSoak = true; // hands-free: watch the scene, not the hats
        _demoAutoFire = true; // with the fight going on in front of it
        if (demo == 'ending_curtain') {
          score = 4210;
          _beginOutro(Ending.justice);
        } else {
          waveClock = 2.5; // the scene's moment comes up right away
        }
        return;
      case 'rare':
        // ?kind=4 walkout, 5 snitch, 6 witness protection, 3 golden bun
        _demoRareKind =
            int.tryParse(Uri.base.queryParameters['kind'] ?? '') ?? 5;
        startRun();
        _beginWave(2);
        intercom.value = null;
        _rareWait = 1;
        return;
      case 'humanbot':
        _demoHuman = true;
        // ?skill=novice|average|good, ?seed=N for repeatable runs.
        final q = Uri.base.queryParameters;
        final seed = int.tryParse(q['seed'] ?? '');
        if (seed != null) _rng = math.Random(seed);
        switch (q['skill']) {
          case 'novice':
            _botReact = (0.35, 0.6);
            _botMiss = 0.25;
            _botGreed = 0.05;
          case 'good':
            _botReact = (0.18, 0.3);
            _botMiss = 0.07;
            _botGreed = 0.01;
        }
        _simSpeed =
            double.tryParse(Uri.base.queryParameters['speed'] ?? '') ?? 1;
        startRun();
        _runStartedAt = realTime;
        return;
      case 'soak':
        // Hands-free playthrough for QA: ?wave=N picks the starting wave.
        final w = int.tryParse(Uri.base.queryParameters['wave'] ?? '') ?? 1;
        _demoSoak = true;
        _demoAutoFire = true;
        startRun();
        if (w > 1) _beginWave(w);
        return;
      case 'outfit_goldenHour':
      case 'outfit_accounting':
      case 'outfit_salad':
        final o = Outfit.values.firstWhere((o) => demo == 'outfit_${o.id}');
        data.unlockOutfit(o);
        data.equipOutfit(o);
        startRun();
        _beginWave(2);
        intercom.value = null;
        _demoAutoFire = true;
        return;
      case 'encounters':
        // ChatGPT's encounters, forced on: Linda, a rare event, the vending machine.
        startRun();
        _beginWave(3);
        intercom.value = null;
        linda.wait = 0;
        _rareWait = 1.5;
        _vendingTokens = 1;
        waveClock = 8;
        return;
      case 'linda':
      case 'linda_glasses':
      case 'linda_folder':
      case 'linda_antenna':
        startRun();
        _beginWave(2);
        intercom.value = null;
        spawnTimer = 999;
        linda.wait = 0;
        linda.update(0.01, allowed: true, screenWidth: size.x);
        linda
          ..x = size.x * 0.32
          ..dir = 1
          ..sunglasses = demo == 'linda_glasses'
          ..accounting = demo == 'linda_folder'
          ..antenna = demo == 'linda_antenna'
          ..line = demo == 'linda_antenna' ? 'WHAT ANTENNA.' : null
          ..lineT = demo == 'linda_antenna' ? 99 : 0;
        return;
      case 'linda_fever':
        startRun();
        _beginWave(2);
        intercom.value = null;
        linda.wait = 0;
        linda.update(0.01, allowed: true, screenWidth: size.x);
        linda.x = size.x * 0.32;
        _startFever();
        return;
      case 'modifiers':
        data.markTutorialComplete();
        data.toggleModifier(ShiftModifier.blackFriday);
        data.toggleModifier(ShiftModifier.oshaNightmare);
        overlays.add(ovShiftModifiers);
        return;
      case 'props':
        // Wave 4 (gas station) with OSHA barrels, Alvie talking.
        data.toggleModifier(ShiftModifier.oshaNightmare);
        startRun();
        _beginWave(4);
        intercom.value = null;
        alvieSay(AlvieMoment.rareEnemy, force: true);
        return;
      case 'daily':
        overlays.add(ovDaily);
        return;
      case 'secret':
        data.markEndingSeen(Ending.healthy.name);
        overlays.add(ovSecret);
        return;
      case 'shop_outfits':
        for (final o in Outfit.values) {
          data.unlockOutfit(o);
        }
        data.equipOutfit(Outfit.wantedOutlaw);
        overlays.add(ovShop);
        return;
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
    final playDemo = RegExp(r'^play(\d+)$').firstMatch(demo);
    if (playDemo != null) {
      // e.g. YP_DEMO=play9: a real, hand-played run from that wave (the
      // aliens already part of the story), for playtesting late waves.
      _aliensLanded();
      startRun();
      _beginWave(int.parse(playDemo.group(1)!).clamp(1, finalWave));
      return;
    }
    final lookDemo = RegExp(r'^look(\d+)(hv)?$').firstMatch(demo);
    if (lookDemo != null) {
      // ...hv: the same with High Visibility on.
      if (lookDemo.group(2) != null) data.highVisibility = true;
      // e.g. YP_DEMO=look8: a still of that wave's light, with burgers and
      // salads held mid-road, for checking contrast.
      _beginWave(int.parse(lookDemo.group(1)!));
      _updateSky(60); // straight to that wave's light
      intercom.value = null;
      banners.clear();
      spawnTimer = 999;
      _demoSoak = true;
      for (var i = 0; i < 7; i++) {
        _spawn(i % 3 == 1 ? TargetKind.salad : TargetKind.classic);
      }
      Future<void>.delayed(const Duration(milliseconds: 2500), () {
        for (final t in targets) {
          t.freeze = 999;
        }
      });
      return;
    }
    final waveDemo = RegExp(r'^wave(\d+)$').firstMatch(demo);
    if (waveDemo != null) {
      // e.g. YP_DEMO=wave8: that wave's sky, intercom line and Alvie, on autofire.
      _beginWave(int.parse(waveDemo.group(1)!));
      _demoAutoFire = true;
      for (var i = 0; i < 4; i++) {
        _spawn(i.isEven ? TargetKind.classic : TargetKind.tumbleweed);
      }
      return;
    }
    switch (demo) {
      case 'burger_showcase':
        // Every new burger state, parked in place for a screenshot.
        _beginWave(2);
        intercom.value = null;
        banners.clear();
        spawnTimer = 999;
        Target park(
          String asset,
          double width,
          double fx,
          double fy, {
          TargetKind kind = TargetKind.classic,
          String? flag,
        }) {
          final t =
              _makeTarget(kind, asset, size.x * width, motion: Motion.fixed)
                ..x = size.x * fx
                ..baseY = size.y * fy
                ..y = size.y * fy
                ..flag = flag;
          targets.add(t);
          return t;
        }
        park('burger_taunt', 0.3, 0.27, 0.24).taunting = true;
        popups.add(
          _obtainPopup(
            '*NYEH!*',
            size.x * 0.27,
            size.y * 0.17,
            size: 15,
            font: GameText.deadpan,
          ),
        );
        park('burger_foil', 0.3, 0.73, 0.24, kind: TargetKind.doubleBacon);
        park(
          'burger_foil_damaged',
          0.32,
          0.27,
          0.4,
          kind: TargetKind.doubleBacon,
        );
        popups.add(
          _obtainPopup(
            'FOIL RIPPED!',
            size.x * 0.27,
            size.y * 0.33,
            color: const Color(0xFFE0E6F5),
            size: 18,
          ),
        );
        park(
          'burger_classic',
          0.17,
          0.73,
          0.41,
          kind: TargetKind.ninetyNine,
          flag: '99¢',
        );
        park('slider_box', 0.26, 0.3, 0.56, kind: TargetKind.sliderBox);
        for (var i = 0; i < 3; i++) {
          park(
            'slider_mini',
            0.12,
            0.58 + i * 0.13,
            0.56,
            kind: TargetKind.miniSlider,
          );
        }
      case 'firstsalad':
        // Run one's salad, a second before it arrives (can't die).
        _demoFirstShift = true;
        startRun();
        _beginWave(2);
        intercom.value = null;
        banners.clear();
        waveClock = 5;
        _demoSoak = true;
        return;
      case 'taunt':
        // Wave 2, can't die, no banners: watch the Pickle Taunt read.
        startRun();
        _beginWave(2);
        intercom.value = null;
        banners.clear();
        _demoSoak = true;
        return;
      case 'burgers':
      case 'burgers_auto':
        _beginWave(5);
        _demoAutoFire = demo == 'burgers_auto';
        for (final k in [
          TargetKind.classic,
          TargetKind.classic,
          TargetKind.sliderBox,
          TargetKind.ninetyNine,
          TargetKind.doubleBacon,
        ]) {
          _spawn(k);
        }
      case 'ending_healthy':
        wave = 4;
        score = 410;
        saladsShot = 3;
        startHealthyEnding();
      case 'ending_alvie':
        wave = finalWave;
        score = 5120;
        alviePetsThisRun = Tuning.alvieEndingPets;
        _startVictory(Ending.alvie);
      case 'ending_flawless':
        wave = finalWave;
        score = 6400;
        _startVictory(Ending.flawless);
      case 'victory':
        wave = finalWave;
        score = 4210;
        goldEarned = 19;
        _startVictory();
      // The secret ending at Wave 25, and the real one at Wave 30.
      case 'twist':
        data.reachChapter(Chapter.corporate);
        wave = Chapter.twistWave;
        score = 21400;
        _startVictory(Ending.corporate);
      case 'finale':
        data.reachChapter(Chapter.mothership);
        wave = Chapter.finaleWave;
        score = 30500;
        _startVictory(Ending.mothership);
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
      case 'fx':
        // Photosensitivity worst case (QA only): ?weapon=<id> fired as fast
        // as it allows into a crowd of Double Bacons, which explode;
        // &fever=1 adds the Fever Dream, &boss=1 the Angry Customer.
        final q = Uri.base.queryParameters;
        final wpn = Weapon.values.firstWhere(
          (x) => x.name == q['weapon'],
          orElse: () => Weapon.rustySixShooter,
        );
        data.addGold(999);
        data.purchase(wpn);
        weapon = wpn;
        _beginWave(6);
        intercom.value = null;
        _demoFx = true;
        if (q['fever'] == '1') _startFever();
        if (q['boss'] == '1') _spawnCustomer();
      case 'hats':
        data.unlockHat(Hat.paperCrown);
        data.equipHat(Hat.paperCrown);
        _unlockHat(Hat.tinFoil);
      case 'action':
        _beginWave(3);
        _demoAutoFire = true;
        for (var i = 0; i < 4; i++) {
          _spawn(i.isEven ? TargetKind.classic : TargetKind.doubleBacon);
        }
        _spawn(TargetKind.curlyFry);
      case 'clog':
        data.addGold(50);
        data.purchase(Weapon.ketchupCannon);
        weapon = Weapon.ketchupCannon;
        _beginWave(2);
        _spawn(TargetKind.classic);
        _spawn(TargetKind.classic);
        _clog();
      case 'ranch':
        _beginWave(4);
        _spawn(TargetKind.classic);
        _spawn(TargetKind.doubleBacon);
        final packet =
            _makeTarget(
                TargetKind.ranch,
                'hazard_ranch_packet',
                size.x * 0.26,
                motion: Motion.road,
              )
              ..x = size.x / 2
              ..y = size.y / 2;
        _ranchOnLens(packet);
        for (var i = 0; i < 6; i++) {
          smudges.add(
            Smudge(
              Offset(size.x * 0.2 + i * 30, size.y * 0.55),
              Offset(size.x * 0.2 + i * 30 + 40, size.y * 0.5),
              26,
            ),
          );
        }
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
        goldEarned = 8;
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
        // ?cause=salad|classic|doubleBacon|slider|boss|customer,
        // plus &blind=1 (ranch) or &greedy=1 (Supersize).
        final q = Uri.base.queryParameters;
        lastDeathCause = DeathCause.values.firstWhere(
          (c) => c.name == q['cause'],
          orElse: () => DeathCause.salad,
        );
        saladsShot = lastDeathCause == DeathCause.salad ? 1 : 0;
        _diedBlind = q['blind'] == '1';
        _diedGreedy = q['greedy'] == '1';
        _lastThrown = q['thrown'];
        _finishGameOver();
    }
    if (const {'action', 'clog', 'ranch', 'customer'}.contains(demo)) {
      // Store screenshots: no intercom or WAVE title over the action.
      intercom.value = null;
      _intercomTimer = 0;
      banners.removeWhere((b) => b.title.startsWith('WAVE'));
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
    final loc = propField.location;
    final bg = art[_backdropFor(loc)];
    final s = math.max(w / bg.width, h / bg.height);
    final bw = bg.width * s, bh = bg.height * s;
    // A phone crops the painting's sides; the After-Hours Ferris wheel
    // sits at the far right, so that painting leans right to keep it.
    final lean = _backdropFor(loc) == 'bg_fair_night' ? 0.7 : 0.5;
    _bgRect = Rect.fromLTWH((w - bw) * lean, (h - bh) / 2, bw, bh);
    // Each location's road vanishes at its own spot in the painting.
    final custom = art.hasCustom(_backdropFor(loc));
    horizonY =
        _bgRect.top +
        bh * (custom ? loc.horizon : Tuning.placeholderHorizonFromTop);
    vanishX =
        _bgRect.left +
        bw * (custom ? loc.vanishX : Tuning.placeholderRoadVanishX);
    pattyWidth = math.min(w * 0.46, 240);
    groundY = _pattyFeet - _pattyHeight * 0.5;
    // Linda keeps to the open ground of this painting.
    final field = _lindaField(_backdropFor(loc));
    var lo = field.$1 <= 0
        ? 0.0
        : (_bgRect.left + bw * field.$1) / w + _lindaClear;
    var hi = field.$2 >= 1
        ? 1.0
        : (_bgRect.left + bw * field.$2) / w - _lindaClear;
    lo = lo.clamp(0.0, 0.8);
    hi = hi.clamp(lo + 0.2, 1.0);
    linda
      ..fieldLo = lo
      ..fieldHi = hi;
    _layoutProps();
  }

  /// Half of Linda's width as a fraction of the screen: how far her centre
  /// stays from a building's edge.
  double get _lindaClear => size.x > 0 ? (_lindaW / 2 + 6) / size.x : 0;

  /// The open ground at Linda's feet in each painting, as fractions of the
  /// painting's width. She never walks through a building: the Drive-Thru
  /// stand fills the right of its field, and the gas station the middle of
  /// its own (she keeps to the open desert on the right there).
  (double, double) _lindaField(String backdrop) => switch (backdrop) {
    'bg_desert_sunset' => (0.0, 0.5),
    'bg_gas_station' => (0.74, 1.0),
    _ => (0.0, 1.0),
  };

  /// The backdrop for [l] (falls back to the desert if its art is missing).
  String _backdropFor(Location l) => l == Location.countyFair && afterHours
      ? 'bg_fair_night'
      : (l == Location.mothership &&
            _breached &&
            art.hasCustom('bg_mothership_breach'))
      ? 'bg_mothership_breach'
      : (art.hasCustom(l.backdrop) ? l.backdrop : 'bg_desert_sunset');

  /// Wave 30: the tank gives way and the Final Pickle gets out. The
  /// painting crossfades to the broken tank (no flash: a shake and a crash).
  void _pickleBreach() {
    if (_breached) return;
    if (art.isLoaded) {
      _prevBackdrop = _backdropFor(propField.location);
      _bgFade = 1;
    }
    _breached = true;
    sound.play(Sfx.glassBreak, volume: 0.9, rate: 0.8);
    haptics.bossHit();
    _shakeLight(10);
  }

  /// Crossfade from the previous location's backdrop.
  String? _prevBackdrop;
  double _bgFade = 0;

  /// Tests: the painting on screen, and how much of the last one remains.
  @visibleForTesting
  String get debugBackdrop => _backdropFor(propField.location);
  @visibleForTesting
  double get debugBackdropFade => _bgFade;

  void _setLocation(Location l) {
    if (art.isLoaded && l != propField.location) {
      _prevBackdrop = _backdropFor(propField.location);
      _bgFade = 1;
    }
    if (l != propField.location) rubble.clear();
    propField.setLocation(
      l,
      osha: _mod(ShiftModifier.oshaNightmare),
      hasArt: (a) => art.isLoaded && art.hasCustom(a),
    );
    if (art.isLoaded) _layout(); // new road, new horizon
  }

  void _layoutProps() {
    if (!art.isLoaded || size.x < 2) return;
    propField.layout(
      screen: Size(size.x, size.y),
      horizonY: horizonY,
      groundY: groundY,
      backdrop: _bgRect,
      aspect: (a) {
        if (a == 'hazard_tumbleweed' || art.hasCustom(a)) {
          final img = art[a];
          return img.height / img.width;
        }
        return const {
              'prop_barrel': 1.3,
              'prop_vehicle': 0.55,
              'prop_sign': 0.95,
              'prop_booth': 1.15,
              'prop_cactus': 3.0,
            }[a] ??
            1.0;
      },
    );
  }

  double get _pattyFeet => size.y - safeArea.bottom - (kIsWeb ? 18 : 6);
  double get _pattyHeight {
    final img = art['patty_idle'];
    return pattyWidth * img.height / img.width;
  }

  // ------------------------------------------------------------------
  // The title painting (lib/ui/key_art_stage.dart paints it, under the
  // playfield; the menu writes the title over it)
  // ------------------------------------------------------------------

  /// What the painting behind the game is doing.
  final ValueNotifier<KeyArtMode> keyArt = ValueNotifier(KeyArtMode.menu);

  /// Seconds into the opening (the menu's clock; the painting follows it).
  final ValueNotifier<double> revealClock = ValueNotifier(0);

  /// The whole window (the playfield is centred in it, full height). Null
  /// until the app reports it: then the playfield is the window.
  Size? windowSize;

  /// The next time the menu appears, the opening plays first (each launch,
  /// and after the pickle intro).
  bool _revealPending = true;

  /// The first wave fading in over the painting (1: fully in).
  double _sceneFade = 1;

  /// PULL UP TO THE WINDOW, under way: seconds until the shift starts.
  double? _leaveMenuIn;
  VoidCallback? _leaveMenuThen;

  /// Seconds until Alvie notices what time it is.
  double? _lateIn;

  /// The menu shows the painting instead of the live scene.
  bool get _paintingOnly =>
      (state == GameState.title || state == GameState.intro) &&
      art.hasCustom(KeyArt.name);

  /// Where the painting is, in playfield coordinates (the menu's layout).
  ArtPlacement get keyArtPlacement {
    final win = windowSize ?? Size(size.x, size.y);
    final p = KeyArt.place(win, topInset: safeArea.top);
    return ArtPlacement(
      p.origin - Offset((win.width - size.x) / 2, 0),
      p.scale,
    );
  }

  /// The painted Alvie, if any of him is on screen (then the animated one
  /// stays off the menu, so there is only ever one Alvie).
  Rect? get _paintedAlvie {
    if (!_paintingOnly || !hasLayout) return null;
    final r = keyArtPlacement.mapRect(KeyArt.alvie);
    final win = windowSize ?? Size(size.x, size.y);
    final left = -(win.width - size.x) / 2;
    return r.overlaps(Rect.fromLTWH(left, 0, win.width, win.height)) ? r : null;
  }

  /// The opening is done (or was skipped with a tap): the menu is live.
  void finishReveal() {
    if (keyArt.value == KeyArtMode.reveal) keyArt.value = KeyArtMode.menu;
  }

  /// PULL UP TO THE WINDOW: a guitar sting, the menu fades, the camera
  /// pushes in on the drive-thru, Wave 1 fades in, and Alvie checks the
  /// clock.
  void pullUp() {
    if (!_leaveMenu(startRun)) return;
    sound.play(Sfx.clockIn);
    _lateIn = 1.1; // after the strum, as the shift starts
  }

  /// Leaves the menu for a shift through the painting (CHAPTERS and NIGHT
  /// SHIFT too). Elsewhere, or mid-transition, [start] runs as before.
  bool _leaveMenu(VoidCallback start) {
    if (_leaveMenuIn != null) return false;
    if (state != GameState.title || !art.hasCustom(KeyArt.name)) {
      start();
      return true;
    }
    for (final o in _modalOverlays) {
      overlays.remove(o);
    }
    haptics.tap();
    keyArt.value = KeyArtMode.enter;
    _leaveMenuIn = 0.4; // the buttons fade first
    _leaveMenuThen = start;
    return true;
  }

  /// A shift from the menu's other doors, through the same transition.
  void startChapterFromMenu(Chapter c) => _leaveMenu(() => startChapter(c));
  void startNightShiftFromMenu() => _leaveMenu(startNightShift);

  /// The animated Alvie fading in on the menu (0 to 1).
  double _menuAlvieIn = 0;

  /// Linda's shift-opening line, held while Alvie says his piece.
  String? _lindaHeld;
  double _lindaHoldT = 0;

  void _updateKeyArt(double dt) {
    // A pause holds the opening where it is: Alvie's "You're late." and
    // Linda's held opener wait for the shift to resume.
    if (state == GameState.paused) return;
    dt = math.min(dt, 0.1);
    _menuAlvieIn = state == GameState.title && keyArt.value == KeyArtMode.menu
        ? math.min(1.0, _menuAlvieIn + dt / 0.5)
        : 0;
    if (_leaveMenuIn != null) {
      _leaveMenuIn = _leaveMenuIn! - dt;
      if (_leaveMenuIn! <= 0) {
        final start = _leaveMenuThen;
        _leaveMenuIn = null;
        _leaveMenuThen = null;
        start?.call();
        if (_inRun) {
          _sceneFade = 0;
          if (_lateIn != null && linda.line != null) {
            // Alvie gets the first word; Linda's opener waits for him.
            _lindaHeld = linda.line;
            linda
              ..line = null
              ..lineT = 0
              ..modeT += 2.5; // and she lingers to say it
          }
        } else {
          keyArt.value = KeyArtMode.backdrop;
        }
      }
    }
    if (_sceneFade < 1) {
      _sceneFade = math.min(1.0, _sceneFade + dt / 0.9);
      if (_sceneFade >= 1 && keyArt.value == KeyArtMode.enter) {
        keyArt.value = KeyArtMode.backdrop;
      }
    }
    if (_lateIn != null) {
      _lateIn = _lateIn! - dt;
      if (_lateIn! <= 0) {
        _lateIn = null;
        _lindaHoldT = 0;
        if (_inRun) alvieSayLine("You're late.");
      }
    } else if (_lindaHeld != null) {
      _lindaHoldT += dt;
      if (!_inRun || !linda.visible || !linda.isCameo) {
        _lindaHeld = null;
      } else if (_lindaHoldT > 1.4 &&
          _alvieLineT <= 0 &&
          !voice.speaking &&
          linda.line == null) {
        linda
          ..line = _lindaHeld
          ..lineT = 3.2;
        _lindaHeld = null;
      }
    }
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

  // ------------------------------------------------------------------
  // The state machine
  // ------------------------------------------------------------------

  bool get _inAction => state == GameState.playing || state == GameState.boss;
  bool get _inRun => _inAction || state == GameState.tutorial;

  /// A shift is under way (paused counts): Settings says a new difficulty
  /// starts next shift.
  bool get inRun => _inRun || state == GameState.paused;

  /// Overlays owned by each state. Entering a state removes every state
  /// overlay that doesn't belong to it, so screens can never stack.
  static const Map<GameState, List<String>> _stateOverlays = {
    GameState.intro: [ovIntro],
    GameState.title: [ovTitle],
    GameState.paused: [ovPause],
    GameState.gamble: [ovGamble],
    GameState.victory: [ovVictory],
    GameState.gameOver: [ovReceipt],
  };
  static const _allStateOverlays = [
    ovIntro,
    ovTitle,
    ovPause,
    ovGamble,
    ovVictory,
    ovReceipt,
    ovRate,
  ];
  static const _modalOverlays = [
    ovShop,
    ovSettings,
    ovBadges,
    ovStats,
    ovDaily,
    ovSecret,
    ovShiftModifiers,
    ovChapters,
  ];
  GameState _resumeTo = GameState.playing;

  void _enter(GameState next) {
    final prev = state;
    if (prev == next) return;
    state = next;
    _bufferedShot = null;
    _bufferedTarget = null;
    if (next == GameState.title) _tellNews(); // back on the menu: catch up
    // The painting: the opening on launch (and after the pickle intro),
    // the menu, or resting behind everything else.
    if (next == GameState.title) {
      keyArt.value = _revealPending && art.hasCustom(KeyArt.name)
          ? KeyArtMode.reveal
          : KeyArtMode.menu;
      _revealPending = false;
    } else {
      if (next == GameState.intro) _revealPending = true;
      if (keyArt.value != KeyArtMode.enter) keyArt.value = KeyArtMode.backdrop;
    }

    final keep = _stateOverlays[next] ?? const <String>[];
    for (final o in _allStateOverlays) {
      if (!keep.contains(o)) overlays.remove(o);
    }
    // Shop / settings / badges / stats only survive on screens that can open them.
    if (next != GameState.title &&
        next != GameState.paused &&
        next != GameState.gameOver) {
      for (final o in _modalOverlays) {
        overlays.remove(o);
      }
    }
    for (final o in keep) {
      overlays.add(o);
    }

    final live =
        next == GameState.playing ||
        next == GameState.boss ||
        next == GameState.tutorial;
    if (!live || next == GameState.tutorial) {
      // The intercom only talks during the fight (never over menus or cutscenes).
      intercom.value = null;
      _intercomTimer = 0;
    }

    _syncMusic(next);
    switch (next) {
      case GameState.paused:
      case GameState.gameOver:
        sound.duckMusic(true);
      case GameState.victory:
        sound.stopMusic(); // the chaos cuts to dead silence
      case GameState.title:
        _checkOutfits();
        if (prev == GameState.victory) sound.startMusic();
        if (prev == GameState.paused ||
            prev == GameState.victory ||
            prev == GameState.gameOver) {
          sound.duckMusic(false);
        }
      default:
        if (prev == GameState.victory) sound.startMusic();
        if (prev == GameState.paused ||
            prev == GameState.victory ||
            prev == GameState.gameOver) {
          sound.duckMusic(false);
        }
    }
  }

  /// Picks the loop for where the game is: the menu theme, the main
  /// theme, a driving boss track, and a lonely one for the Night Shift.
  void _syncMusic([GameState? s]) {
    final st = s ?? state;
    switch (st) {
      case GameState.boot:
      case GameState.intro:
        sound.setTrack(SoundManager.titleMusic);
      case GameState.title:
        // The main menu has its own theme (and only the menu plays it).
        sound.setTrack(SoundManager.menuMusic);
      case GameState.boss:
        sound.setTrack(SoundManager.bossMusic);
      case GameState.playing:
      case GameState.tutorial:
        sound.setTrack(
          nightShift
              ? SoundManager.nightMusic
              : storyExpansion
              // Each new place has its own tune: bg_motel -> bgm_motel.
              ? 'bgm_${Location.forWave(wave).backdrop.substring(3)}'
              : SoundManager.musicFile,
        );
      case GameState.paused:
      case GameState.gamble:
      case GameState.victory:
      case GameState.gameOver:
        break; // keep whatever was playing
    }
  }

  /// Everything a run touches, back to factory settings. Used by RIDE AGAIN,
  /// MENU and CASH OUT so nothing leaks from one run into the next.
  void _resetRunState() {
    nightRun = false;
    _breached = false;
    _beatWave = 0;
    _cardIn = null;
    _assemblyLeft = 0;
    _laneNext = 0;
    _pairIn = null;
    hatsRefilled = 0;
    _bossBeaten = false;
    _lastEventAt = -100;
    roughPatch = 0;
    voice.reset();
    lights.clear();
    GameText.clearCache();
    pointerCancel();
    _announceQueue.clear();
    _dustQueue.clear();
    _chainQueue.clear();
    _spawnQueue.clear();
    _announceBusy = 0;
    alvieSays.value = null;
    _lastTipWave = -1;
    _vendingTokens = 0;
    _vendingKills = 0;
    _vendingWave = -1;
    _vendingTime = 0;
    _vendingJiggle = 0;
    _vendRock.reset();
    _vendDrops.clear();
    _secretBoss = 0;
    _cartelGuards.clear();
    _rareKind = 0;
    _ufo = null;
    _ufoVictim = null;
    _vendingHatGiven = false;
    _rareAge = 0;
    _rareWait = 150 + _rng.nextDouble() * 300;
    linda.reset();
    _lindaUfoThisRun = false;
    _lindaSucked = false;
    aliens = null;
    alienScene = null;
    postcard = null;
    _scenesThisRun.clear();
    _lindaTakenThisRun = false;
    _storyUfoIn = null;
    _storyUfoWaited = 0;
    _wander = null;
    _shotHeat = 0;
    _storyGraceUntil = 0;
    _sceneWaited = 0;
    _beatWaited = 0;
    _beatPlaying = null;
    // Rolled on the scenery stream so the gameplay stream is untouched.
    _lindaUfoEncore =
        aliensKnown &&
        (debugEncoreRoll ?? rand(0, 1)) < Tuning.lindaUfoEncoreChance;
    _outroEnding = null;
    banter.clear();
    pattySays = null;
    _pattyLineT = 0;
    targets.clear();
    for (final d in debris) {
      _recycleDebris(d);
    }
    debris.clear();
    for (final splat in splats) {
      _recycleSplat(splat);
    }
    splats.clear();
    for (final effect in popups) {
      _recyclePopup(effect);
    }
    popups.clear();
    banners.clear();
    for (final effect in tracers) {
      _recycleTracer(effect);
    }
    tracers.clear();
    for (final effect in flashes) {
      _recycleMuzzleFlash(effect);
    }
    flashes.clear();
    ranchGlobs.clear();
    smudges.clear();
    weapon = data.equipped;
    score = 0;
    goldEarned = 0;
    debugKillGold = 0;
    _goldAccum = 0;
    aimSaves = 0;
    lives = Tuning.startingLives;
    streak = 0;
    wave = 0;
    waveClock = 0;
    wavePart = WavePart.regular;
    spawnTimer = 1.2;
    elapsed = 0;
    timeScale = 1;
    _killCam = 0;
    flashWhite = 0;
    killCamPng.value = null;
    highNoonRemaining = 0;
    _nextHighNoonAt = 0;
    feverRemaining = 0;
    feverBg = 0;
    sepia = 0;
    vignette = 0;
    _lastCloseCall = -100;
    letterbox = 0;
    _letterboxWanted = false;
    deathPan = 0;
    _trauma = 0;
    _rhythm = 0;
    _shakeOffset = Offset.zero;
    gameOverCountdown = null;
    lastDeathCause = DeathCause.unknown;
    _diedBlind = false;
    _diedGreedy = false;
    _lastThrown = null;
    lastShotTime = -1;
    shootPose = 0;
    _aim = 0;
    _aimTarget = 0;
    _pattyKick.reset();
    _poseBlend = 0;
    heat = 0;
    clogged = false;
    unclogProgress = 0;
    frozen = 0;
    _freezeImmune = 0;
    _lastHazard = -100;
    _pendingTapAt = null;
    boss = null;
    customer = null;
    customerLeaving = false;
    machine = null;
    machineSwitch = null;
    iceCreamAt = null;
    _firstSaladSent = false;
    complaints = 0;
    complaintsThisWave = 0;
    supersized = false;
    _pendingSupersize = false;
    _pendingRevenge = false;
    revengeSaladsLeft = 0;
    saladsThisWave = 0;
    tutorialStep = 0;
    tutorialText = null;
    _tutorialTarget = null;
    shotASalad = false;
    badgesThisRun.clear();
    kills.clear();
    earnedBy.clear();
    pettyCrits = 0;
    bestStreak = 0;
    saladsShot = ranchOnLens = customersShot = complaintsTotal = unclogs =
        freezes = 0;
    customerCalmed = false;
    lowBatteryOutlaw = false;
    _ratePromptIn = null;
    stains.clear();
    rubble.clear();
    scraps.clear();
    _spawnQueue.clear();
    _stampedesThatHit.clear();
    alvie.reset();
    alvieSays.value = null;
    _alvieLineT = 0;
    _spareHatUsed = false;
    _spareHatIn = null;
    runModifiers = {};
    maxLives = Tuning.startingLives;
    _chainQueue.clear();
    _chain = 0;
    _setLocation(Location.fastFoodRestaurant);
    ending = Ending.justice;
    alviePetsThisRun = 0;
    lostALife = false;
    traitor = false;
    hatFlights.clear();
    _boardRattle = 0;
    intercom.value = null;
    _intercomTimer = 0;
    sound.resetMusic(); // fever banjo off, playback speed back to 1.0x
  }

  // ------------------------------------------------------------------
  // Flow control (called from the Flutter overlays)
  // ------------------------------------------------------------------

  void finishIntro() {
    data.markIntroSeen();
    _enter(GameState.title);
  }

  void replayIntro() {
    overlays.remove(ovSettings);
    _enter(GameState.intro);
  }

  /// RIDE AGAIN: a new shift from Wave 1.
  void startRun() => _startRunAt(1);

  /// A new shift from a chapter's first wave (the chapter menu, or RETRY
  /// CHAPTER on the receipt). Only chapters already reached can start.
  void startChapter(Chapter c) {
    if (c.index > data.chapterReached.index) return;
    _startRunAt(c.startWave);
  }

  /// RETRY CHAPTER: back to the start of the chapter the last run ended in.
  void retryChapter() => startChapter(lastChapter ?? Chapter.values.first);

  /// Night Shift from the title screen (once unlocked).
  void startNightShift() {
    if (!data.hasUnlockedNightShift) return;
    _startRunAt(finalWave + 1, night: true);
  }

  void _startRunAt(int firstWave, {bool night = false}) {
    _runSerial++;
    _rankAtStart = data.employeeRank;
    if (_botHarness) _botHits.clear();
    haptics.tap();
    _resetRunState();
    difficulty = data.difficulty;
    _checkBattery();
    if (!data.hasCompletedTutorial) {
      _enter(GameState.tutorial);
      _startTutorialStep(1);
    } else {
      _applyModifiers(Set.of(data.activeModifiers));
      // Chosen challenge modifiers mean the player asked for it.
      roughPatch = runModifiers.isEmpty && !_firstShift
          ? data.roughPatchAssist
          : 0;
      _enter(GameState.playing);
      nightRun = night;
      _beginWave(
        firstWave,
        subtitle: night ? 'NIGHT SHIFT. 2X GREASY GOLD.' : null,
      );
      // Every shift opens with Linda in the corner (or, when Wave 1's
      // story is due, with her wandering on a few seconds in).
      if (firstWave == 1) {
        _openWaveOneStory();
      } else if (hasLayout) {
        linda.cameo(size.x);
      }
    }
  }

  /// Locks in the shift modifiers for this run.
  void _applyModifiers(Set<ShiftModifier> mods) {
    runModifiers = mods;
    maxLives = _mod(ShiftModifier.understaffed)
        ? 1
        : Tuning.startingLives + _diff.extraHats;
    lives = maxLives;
    if (_mod(ShiftModifier.budgetCuts)) weapon = Weapon.rustySixShooter;
    for (final m in mods) {
      data.save.discover('shift.${m.name}'); // Handbook: shift records
    }
    _setLocation(Location.fastFoodRestaurant); // OSHA adds barrels
  }

  void pause() {
    if (!_inRun) return;
    _resumeTo = state;
    pointerCancel();
    _enter(GameState.paused);
  }

  void resume() {
    if (state != GameState.paused) return;
    _enter(_resumeTo);
  }

  /// Settings > Reset All Progress (confirmed): a brand-new save, settings kept.
  Future<void> resetAllProgress() async {
    await data.resetAllProgress();
    _resetRunState();
    alvieCool = false;
    _enter(GameState.title);
    _announce('PROGRESS RESET.', 'Fresh apron. Same grudge.');
  }

  /// The app went to the background (call, notification shade, app switcher):
  /// pause the run, silence the loops and stop the accelerometer. Nothing about
  /// the run itself is lost; coming back shows the Pause menu.
  bool _backgrounded = false;
  double _idleVisualTime = 0;

  void appLifecycleChanged(AppLifecycleState lifecycle) {
    switch (lifecycle) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        pause();
        sound.suspend();
        pointerCancel();
        _backgrounded = true;
        pauseEngine();
        GameText.clearCache();
      case AppLifecycleState.resumed:
        _backgrounded = false;
        _idleVisualTime = 0;
        resumeEngine();
        sound.unsuspend();
    }
  }

  void quitToMenu() {
    _resetRunState();
    _enter(GameState.title);
  }

  void openOverlay(String name) {
    haptics.tap();
    overlays.add(name);
  }

  /// The hidden 5-tap logo trigger on the title screen.
  void openSecretMenu() {
    sound.play(Sfx.radioClick);
    haptics.success();
    overlays.add(ovSecret);
  }

  void closeOverlay(String name) {
    haptics.tap();
    overlays.remove(name);
  }

  /// Android Back button. Returns true if the game handled it.
  bool handleBack() {
    for (final o in [ovRate, ..._modalOverlays]) {
      if (overlays.isActive(o)) {
        closeOverlay(o);
        return true;
      }
    }
    if (victoryReplay && overlays.isActive(ovVictory)) {
      closeReplayedEnding();
      return true;
    }
    switch (state) {
      case GameState.intro:
        finishIntro();
        return true;
      case GameState.playing:
      case GameState.boss:
      case GameState.tutorial:
        pause();
        return true;
      case GameState.paused:
        resume();
        return true;
      case GameState.gameOver:
        quitToMenu();
        return true;
      case GameState.gamble:
      case GameState.victory:
        return true; // answer the speaker / watch the ending
      case GameState.title:
      case GameState.boot:
        return false;
    }
  }

  // ------------------------------------------------------------------
  // Waves
  // ------------------------------------------------------------------

  void _beginWave(int n, {String? subtitle}) {
    final oldBackdrop = art.isLoaded ? _backdropFor(propField.location) : null;
    _breached = false; // a fresh tank every time Wave 30 starts
    _storyHold = 0;
    wave = n;
    _syncMusic(); // Night Shift has its own tune
    data.recordWave(n);
    _checkDaily();
    _checkOutfits();
    final loc = Location.forWave(n, night: nightRun);
    // Story checkpoints: reaching a chapter's first wave saves it for good.
    var checkpoint = false;
    if (!nightRun && !_botHarness) {
      final c = Chapter.forWave(n);
      if (n == c.startWave && data.reachChapter(c)) checkpoint = true;
    }
    if (loc != propField.location) {
      _setLocation(loc);
      _visitLocation(loc);
      // Only announce a move once the location actually looks different.
      if (art.hasCustom(loc.backdrop)) {
        banners.add(
          GameBanner(
            loc.title,
            subtitle: switch (loc) {
              Location.gasStation => 'Last gas for 400 miles. Last stand?',
              Location.countyFair => 'Funnel cake. Ferris wheel. Fury.',
              Location.fastFoodRestaurant =>
                n == finalWave
                    ? 'Back where it started. Final showdown.'
                    : 'Back to the Drive-Thru.',
              // The extended story: the chapter's name.
              _ =>
                'CHAPTER ${Chapter.forWave(n).number}: '
                    '${Chapter.forWave(n).title.toUpperCase()}',
            },
            size: 22,
            color: const Color(0xFFFFCC4D),
            duration: 2.2,
            yFraction: 0.3,
          ),
        );
      }
    }
    // The fair closes for the night: the painting crossfades to its neon.
    final newBackdrop = art.isLoaded ? _backdropFor(propField.location) : null;
    if (oldBackdrop != null && newBackdrop != oldBackdrop) {
      _prevBackdrop = oldBackdrop;
      _bgFade = 1;
    }
    if (afterHours) {
      banners.add(
        GameBanner(
          'THE AFTER-HOURS SPECIAL',
          subtitle: 'The fair is closed. The burgers glow.',
          size: 22,
          color: const Color(0xFFB8F7FF),
          duration: 2.6,
          yFraction: 0.3,
        ),
      );
    }
    waveClock = 0;
    wavePart = WavePart.regular;
    spawnTimer = 1.0;
    saladsThisWave = 0;
    supersized = _pendingSupersize;
    _pendingSupersize = false;
    if (_pendingRevenge) {
      revengeSaladsLeft = Tuning.revengeSalads;
      _revengeTimer = 1.0;
      _pendingRevenge = false;
    }
    // The broken ice cream machine is out of regular play (playtest: one
    // hazard too many, and its flying cones cluttered the road). It stays
    // reachable as a QA scene (?encounter=machine).
    iceCreamAt = null;
    _queueWaveBanter(n);
    _queueChapterCard(n);
    // Now and then, for whoever looks up: a rare sight (never on the first
    // wave or a boss wave, and never in the bot's runs).
    _sightIn =
        !_botHarness &&
            n >= 2 &&
            n < finalWave &&
            !_bossWave &&
            _sceneryRng.nextDouble() < Tuning.sightChancePerWave
        ? 5 + _sceneryRng.nextDouble() * 9
        : null;
    final line = storyLines[n];
    if (line != null) {
      intercom.value = line;
      _intercomTimer = 3.5; // long enough to read the whole line
      sound.play(Sfx.radioClick);
      sound.play(Sfx.speakerCrackle, volume: 0.6);
    }
    banners.add(
      GameBanner(
        'WAVE $n',
        subtitle: supersized
            ? 'SUPERSIZED. 3X GREASY GOLD.'
            : (subtitle ??
                  (checkpoint && n > 1
                      ? 'CHECKPOINT SAVED'
                      : n == 1 && roughPatch > 0
                      ? 'SLOW LUNCH: AN EASIER LINE UNTIL WAVE 7'
                      : (_firstShift || _mod(ShiftModifier.blackFriday)
                            ? null
                            : storyExpansion
                            ? _expansionRhythm
                            : waveRhythms[n]))),
        font: GameText.western,
        size: 46,
        duration: 1.1,
        color: supersized ? const Color(0xFFFFCC4D) : const Color(0xFFFFFFFF),
      ),
    );
  }

  // The 10-wave curve, one even step at a time (about 3% more burgers a
  // wave): learn (1-2), build (3-4), aim (5-6), intensity (7-8), mastery
  // (9-10). Wave 1 is unchanged. Retuned for real reaction times (it was
  // 7% a wave, and Waves 5-9 were walls): docs/DIFFICULTY.md.
  static const _waveIntervals = [
    1.65,
    1.57, // playtest: Wave 2 felt too easy at 1.6
    1.55,
    1.5,
    1.46,
    1.42,
    1.38,
    1.34,
    1.31,
    1.28,
  ];

  /// This run's rough-patch assist (0 = off, 1 = full), locked at the start.
  double roughPatch = 0;

  /// The assist only touches Waves 1-6, where beginners were getting stuck.
  double get _assist => wave < Tuning.roughPatchClearWave ? roughPatch : 0;

  double get _spawnInterval =>
      _baseSpawnInterval *
      _diff.spawn *
      (_mod(ShiftModifier.blackFriday) ? 0.5 : 1) *
      (1 + Tuning.roughPatchSpawn * _assist);

  double get _baseSpawnInterval {
    if (wave <= 0) return _waveIntervals.first;
    if (wave <= finalWave) return _waveIntervals[wave - 1];
    if (storyExpansion) {
      // A fresh start at every new place, then 0.04 s tighter a wave.
      return Tuning.chapterIntervals[_expansionChapter] -
          Tuning.chapterStep * _paceStep;
    }
    // Night Shift opens at Wave 9 density (the bot runs showed Wave 11 at
    // full Wave 10 pressure was a wall) and tightens 0.03 s a wave.
    return math.max(0.9, 1.3 - (wave - finalWave - 1) * 0.03);
  }

  /// Waves 3-7 each get their own beat from the same enemies, so the middle
  /// of a run isn't one long faster-and-faster wave. Each pattern keeps
  /// about the same number of burgers per wave as the flat pace it replaced.
  bool get _rhythmOn =>
      !_firstShift &&
      wave >= 3 &&
      wave <= 7 &&
      wavePart == WavePart.regular &&
      !isFever &&
      !supersized &&
      !_mod(ShiftModifier.blackFriday);

  static const waveRhythms = {
    3: 'DOUBLE TROUBLE', // mostly Double Bacons, at a gentler pace
    4: 'LUNCH RUSH', // 5 s lull, 3 s rush, repeat
    5: 'SIDE ORDERS', // slower, but more salads and curly fries to read
    6: 'CALM BEFORE THE CONE', // quiet half, then the dessert crowd
    7: 'STAMPEDE', // burgers arrive two at a time, with gaps between
  };

  /// Spawn-interval multiplier for the current moment of a rhythm wave.
  double get _rhythmPace => _rhythmOn ? rhythmPaceAt(wave, waveClock) : 1;

  /// The base spawn interval of each of the 10 waves (for tests and docs).
  static List<double> get waveIntervals => List.unmodifiable(_waveIntervals);

  /// The rhythm multiplier for [wave] at [waveClock] seconds into it.
  static double rhythmPaceAt(int wave, double waveClock) {
    return switch (wave) {
      3 => 1.25,
      // The rush (0.85) used to be 0.65: denser than Wave 8 on the first
      // wave of a new location. Same average, no wall.
      // (Now 0.92 against a flatter curve: still no denser than Wave 6.)
      4 => waveClock % 8 < 5 ? 1.2 : 0.92,
      5 => 1.12,
      6 => waveClock < 11 ? 1.15 : 1.0,
      7 => 2.2,
      _ => 1,
    };
  }

  /// Target speed: gentle on Wave 1, sweaty by Wave 10, still creeping up in endless.
  double get _speed =>
      (1 +
          (storyExpansion
              // The extended story: each place starts at Wave 6 speed and
              // climbs to Wave 8. Patterns get harder, not the speed.
              ? (Tuning.chapterSpeedFromWave - 1 + _paceStep) *
                    Tuning.speedPerWave
              : wave > finalWave
              // Night Shift: back to Wave 8 speed, creeping up each wave.
              ? 7 * Tuning.speedPerWave +
                    math.min(0.4, (wave - finalWave - 1) * 0.02)
              : (math.min(wave, finalWave) - 1).clamp(0, 9) *
                    Tuning.speedPerWave)) *
      (_mod(ShiftModifier.extraGreasy) ? 1.3 : 1) *
      _diff.speed *
      (1 - Tuning.roughPatchSpeed * _assist);

  /// Bosses on Waves 3, 5, 7, 9 and 10; every wave in endless; the last
  /// wave of each extended-story chapter (13, 16, 19, 22, 25, 30).
  bool get _bossWave => nightShift
      ? true
      : storyExpansion
      ? wave == Chapter.forWave(wave).endWave
      : const {3, 5, 7, 9, 10}.contains(wave);

  /// Angry Customer on 5 and 9 (and even endless waves); Triple-Decker
  /// otherwise. The extended story's places each have their own boss.
  bool get _customerWave =>
      !_firstShift &&
      (nightShift ? wave.isEven : !storyExpansion && (wave == 5 || wave == 9));

  /// 0-5: which extended-story chapter (Motel .. Mothership).
  int get _expansionChapter =>
      (Chapter.forWave(wave).index - Chapter.motel.index).clamp(0, 5);

  int get _bossHp =>
      (storyExpansion
              ? Tuning.chapterBossHp[_expansionChapter] * _diff.bossHp
              : switch (wave) {
                      // (12/18/28 with realistic tapping and the side orders was
                      // too tight for the walk-in: docs/DIFFICULTY.md)
                      3 => 10,
                      7 => 15,
                      10 => 23,
                      _ => math.min(30, 20 + math.max(0, wave - finalWave - 1)),
                    } *
                    _diff.bossHp)
          .round();

  void _updateWave(double dt) {
    switch (wavePart) {
      case WavePart.regular:
        if (!machineActive) waveClock += dt;
        if (iceCreamAt != null && waveClock >= iceCreamAt! && !isFever) {
          if (_hazardBusy ||
              _specialOnScreen ||
              !_eventCalm ||
              _encounterBusy()) {
            iceCreamAt = iceCreamAt! + 1; // wait out the chaos cooldown
          } else {
            iceCreamAt = null;
            _startIceCreamMachine();
          }
        }
        // A boss waits for an alien scene to finish: the story never runs
        // into a fight.
        if (waveClock >= Tuning.waveLength &&
            !machineActive &&
            !_storyUfoHolds &&
            !(_bossWave && alienScene != null)) {
          if (!_bossWave) {
            _waveCleared();
            return;
          }
          wavePart = WavePart.bossWarning;
          if (_aboard) _pickleBreach();
          _partTimer = Tuning.bossWarning;
          _breath(1.8); // the quiet before the boss
          if (_customerWave) {
            _announceCustomer();
          } else {
            _announceBoss();
          }
        }
      case WavePart.bossWarning:
        _partTimer -= dt;
        // The wave's story conversation (if it fell back to this quiet
        // moment) finishes before the boss arrives. Never more than 12 s.
        if (_partTimer <= 0 &&
            _beatWave == wave &&
            !banter.idle &&
            _storyHold < 12) {
          _storyHold += dt;
          _partTimer = 0.05;
        }
        if (_partTimer <= 0) {
          _storyHold = 0;
          if (_customerWave) {
            _spawnCustomer();
            wavePart = WavePart.angryCustomer;
          } else {
            _spawnBoss();
            wavePart = WavePart.managersSpecial;
          }
          _enter(GameState.boss);
          alvieSay(AlvieMoment.bossFight);
        }
      case WavePart.managersSpecial:
        _updateSecretBoss(dt);
        if (boss == null || boss!.dead) {
          boss = null;
          _waveCleared();
        }
      case WavePart.angryCustomer:
        _updateCustomer(dt);
      case WavePart.cleared:
        _partTimer -= dt;
        if (_partTimer <= 0 && gameOverCountdown == null) {
          final secret = wave == finalWave
              ? secretEndingFor(
                  lostALife: lostALife,
                  saladsShot: saladsShot,
                  alviePets: alviePetsThisRun,
                )
              : null;
          if (secret != null ||
              (wave == finalWave && !data.hasUnlockedNightShift)) {
            _partTimer = 999; // the lead-in takes it from here
            _beginOutro(secret ?? Ending.justice);
          } else if (storyExpansion && wave == twistWave) {
            _partTimer = 999; // Corporate wanted a word. Linda has several.
            _beginOutro(Ending.corporate);
          } else if (storyExpansion && wave == storyFinale) {
            _partTimer = 999; // the last pickle
            _beginOutro(Ending.mothership);
          } else if (_bossWave &&
              !_firstShift &&
              (nightShift || wave < finalWave - 1)) {
            // The speaker only talks after a boss, and never right before
            // the finale: a Supersized Wave 10 was the wall in the bot runs.
            // Not in the extended story either: every boss there is the end
            // of a chapter, and a new place starts fresh (no Supersizing).
            _showGamble();
          } else {
            _beginWave(wave + 1);
          }
        }
    }
  }

  // ------------------------------------------------------------------
  // Wave 10 victory: "Justice Was Served" -> Night Shift
  // ------------------------------------------------------------------

  /// Which secret ending a Wave 10 clear earns, if any. The true ending wins ties.
  static Ending? secretEndingFor({
    required bool lostALife,
    required int saladsShot,
    required int alviePets,
  }) {
    if (!lostALife && saladsShot == 0) return Ending.flawless;
    if (alviePets >= Tuning.alvieEndingPets) return Ending.alvie;
    return null;
  }

  void _startVictory([Ending which = Ending.justice]) {
    ending = which;
    data.unlockNightShift();
    data.markEndingSeen(which.name);
    if (which == Ending.alvie || alviePetsThisRun >= Tuning.alvieEndingPets) {
      data.crownAlvie(); // he owns the franchise now
    }
    if (which == Ending.flawless) {
      _earn(Badge.perfectOrder, announce: false);
      if (data.save.discover('award.employee_month')) {
        data.addGold(250);
        _unlockHat(Hat.paperCrown);
      }
    }
    if (which == Ending.corporate && !_botHarness) {
      // The twist. Nobody is told this achievement exists until now.
      _lindaFound(
        'award.linda_whole_time',
        'IT WAS LINDA THE WHOLE TIME',
        'She signs the paychecks. She denied the raises.',
      );
    }
    victoryReplay = false;
    _enter(GameState.victory);
    if (_botHarness) {
      debugClears.add(wave);
      // On into the extended story (the bot plays the whole campaign),
      // and into Night Shift after the finale.
      which == Ending.mothership ? keepBlasting() : continueStory();
      return;
    }
    if (_demoHuman) {
      debugPrint(
        'HUMANBOT run=${_botRuns + 1} CLEARED_WAVE_10 ending=${which.name} '
        'time=${(realTime - _runStartedAt).toStringAsFixed(0)}s',
      );
    }
    if (_demoSoak || _demoHuman) {
      Future<void>.delayed(
        const Duration(seconds: 4),
        which == Ending.mothership ? keepBlasting : continueStory,
      );
    }
  }

  /// Secret joke ending: three salads in one run. Patty hangs up her spurs.
  void startHealthyEnding() {
    if (traitor) return;
    traitor = true;
    ending = Ending.healthy;
    lastDeathCause = DeathCause.salad;
    gameOverCountdown = null;
    _letterboxWanted = false;
    highNoonRemaining = 0;
    if (isFever) _endFever();
    clogged = false;
    _unlockHat(Hat.lettuceWig);
    data.markEndingSeen(Ending.healthy.name);
    victoryReplay = false;
    _enter(GameState.victory);
  }

  /// Tests only: parks a target on screen (stationary) and returns it, so a
  /// test can tap it through the real input path (pointerDown -> shot).
  @visibleForTesting
  Target debugPlace(
    TargetKind kind,
    Offset at, {
    Motion motion = Motion.fixed,
  }) {
    final asset = switch (kind) {
      TargetKind.salad => 'hazard_soggy_salad',
      TargetKind.customer => 'boss_angry_customer',
      TargetKind.doubleBacon => 'burger_foil',
      _ => 'burger_classic',
    };
    final width = size.x * (kind == TargetKind.customer ? 0.4 : 0.25);
    final t = _makeTarget(kind, asset, width, motion: motion)..baseY = at.dy;
    t
      ..x = at.dx
      ..y = at.dy;
    targets.add(t);
    if (kind == TargetKind.customer) customer = t;
    return t;
  }

  /// Tests only: a salad parked in the open (see [debugPlace]).
  @visibleForTesting
  Offset debugPlaceSalad() {
    final t = debugPlace(TargetKind.salad, Offset(size.x * 0.3, size.y * 0.45));
    return Offset(t.x, t.y);
  }

  /// After the spa flutes: print the (traitorous) Death Receipt.
  void finishHealthyEnding() => _finishGameOver();

  /// KEEP BLASTING: straight into Wave 11, streak intact, Night Shift on.
  void keepBlasting() {
    _enter(GameState.playing);
    nightRun = true;
    _beginWave(finalWave + 1, subtitle: 'NIGHT SHIFT. 2X GREASY GOLD.');
  }

  /// CONTINUE THE STORY: on from an ending into the next chapter, streak
  /// intact: Wave 10 into Chapter 5 (the Motel), and the twist at Wave 25
  /// into Chapter 10 (after that building).
  void continueStory() {
    _enter(GameState.playing);
    nightRun = false;
    _beginWave(wave >= twistWave ? twistWave + 1 : finalWave + 1);
  }

  /// CASH OUT: bank the run and ride home to the title screen.
  void cashOut() {
    data.save.recordModifierScore(ShiftModifier.keyFor(runModifiers), score);
    data.recordRun(score: score, gold: goldEarned, wave: wave);
    data.completeRun();
    quitToMenu();
  }

  void replayEnding([Ending which = Ending.justice]) {
    overlays.remove(ovSettings);
    overlays.remove(ovSecret);
    ending = which;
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
    _alvieStretch = 1.6;
    if (!_bossWave) _breath(1.1); // the exhale after a wave
    if (!_firstShift) _tellNews();
    if (wave != finalWave) sound.play(Sfx.waveClear, volume: 0.8);
    if (state == GameState.boss) _enter(GameState.playing);
    if (!shotASalad && wave >= Tuning.paperCrownWaves) {
      _unlockHat(Hat.paperCrown);
    }
    // Only a fight actually won: a boss that walked into Patty took its hat.
    final won = _customerWave || _bossBeaten;
    _bossBeaten = false;
    // Chapter done: a check mark on the map.
    final c = chapter;
    if (c != null &&
        wave == c.endWave &&
        !_botHarness &&
        data.clearChapter(c)) {
      _chapterRewards(c);
    }
    if (_bossWave &&
        won &&
        (wave < finalWave || (storyExpansion && wave < storyFinale)) &&
        _diff.bossRefill &&
        lives < maxLives &&
        !_mod(ShiftModifier.noRefunds) &&
        gameOverCountdown == null) {
      // Break time: a fight won gives a lost hat back (Casual and Classic).
      lives += 1;
      hatsRefilled += 1;
      banners.add(
        GameBanner(
          '+1 HAT',
          subtitle: 'BREAK TIME.',
          size: 30,
          duration: 1.2,
          color: const Color(0xFFFFCC4D),
          yFraction: 0.3,
        ),
      );
      sound.play(Sfx.tipJar);
      haptics.success();
    }
    wavePart = WavePart.cleared;
    // A longer exhale after a boss or the Angry Customer.
    _partTimer = _bossWave ? Tuning.afterBossRest : 1.8;
    _maybePostcard();
    supersized = false;
  }

  void _showGamble() {
    sound.play(Sfx.speakerCrackle);
    haptics.tap();
    _enter(GameState.gamble);
    if (_botHarness) {
      answerSupersize(_rng.nextDouble() < 0.4); // some players get greedy
      return;
    }
    if (_demoSoak || _demoHuman) {
      Future<void>.delayed(
        const Duration(seconds: 2),
        () => answerSupersize(_rng.nextBool()),
      );
    }
  }

  /// Called by the drive-thru speaker overlay.
  void answerSupersize(bool yes) {
    _enter(GameState.playing);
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
        _addTarget(t);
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
        _addTarget(t);
        _tutorialTarget = t;
      case 3:
        tutorialText =
            '*bzzt* STEP 2: Clogged! Tap the gun ${Tuning.tapsToUnclog} times to unclog.';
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
          // No salad card: the first shift's one salad teaches it, and
          // Alvie says the mistake if they make it.
          _startTutorialStep(3);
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
    // The first real shift gets its difficulty's hats like any other.
    _applyModifiers(Set.of(data.activeModifiers));
    _enter(GameState.playing);
    _beginWave(1, subtitle: "YOU'RE READY, PARTNER.");
    // A brand-new player's real Wave 1 opens with Linda too.
    _openWaveOneStory();
  }

  @visibleForTesting
  void debugFinishTutorial() => _finishTutorial();

  /// Tests: the player clears the screen (no score, no drops).
  @visibleForTesting
  void debugClearTargets() {
    machine = null; // shot to pieces along with everything else
    machineSwitch = null;
    targets.clear();
    ranchGlobs.clear(); // and the lens wiped
  }

  // ------------------------------------------------------------------
  // Update loop
  // ------------------------------------------------------------------

  @override
  void update(double dt) {
    if (_backgrounded) return;
    super.update(dt);
    if (!art.isLoaded) return;
    // Menus retain their ambient animation at a lower simulation cadence.
    if (state == GameState.title || state == GameState.paused) {
      _idleVisualTime += dt;
      if (_idleVisualTime < 1 / 30) return;
      dt = _idleVisualTime;
      _idleVisualTime = 0;
    } else {
      _idleVisualTime = 0;
    }
    _updateKeyArt(dt);
    if (showPerf) _trackPerf(dt);
    _adaptEffects(dt);
    dt = dt.clamp(0.0, 1 / 20) * _simSpeed;
    realTime += dt;
    _lastDt = dt;
    _updateLinda(dt);
    _updateUfoLindaDemo(dt);
    _updateRare(dt);
    _updateAliens(dt);
    _updateStory(dt);
    _updateVoices(dt);
    _updateAmbience(dt);
    _updateVending(dt);

    _updateStoryFocus(dt);
    final dustDt = dt * (1 - Tuning.storyFocusDust * _storyFocus);
    for (final d in dust) {
      d.update(dustDt, screen);
    }
    if (_alvieBounce > 0) _alvieBounce = math.max(0, _alvieBounce - dt * 4);
    _updateSky(dt);
    if (_intercomTimer > 0) {
      _intercomTimer -= dt;
      if (_intercomTimer <= 0) intercom.value = null;
    }
    if (_boardRattle > 0) _boardRattle = math.max(0, _boardRattle - dt * 2.5);
    if (_boardRattle > 0.6 && _rng.nextDouble() < 1 - math.exp(-41.6 * dt)) {
      // Dust shaken loose from the wanted board.
      _spray(
        'soft_dot',
        Offset(58 + rand(-30, 30), _hudTop + 50),
        1,
        size.x * 0.02,
        10,
        40,
        tint: const Color(0xFFBFA27A),
      );
    }
    stains.removeWhere((st) => !st.update(dt));
    rubble.removeWhere((r) => !r.update(dt));
    propField.update(dt);
    if (_bgFade > 0) _bgFade = math.max(0, _bgFade - dt / 1.2);
    _updateChain(dt);
    _updateAnnouncements(dt);
    if (_alvieLineT > 0) {
      _alvieLineT -= dt;
      _alvieBubbleAge += dt;
      if (_alvieLineT <= 0) alvieSays.value = null;
    }
    if (_spareHatIn != null && state != GameState.paused) {
      _spareHatIn = _spareHatIn! - dt;
      if (_spareHatIn! <= 0) {
        _spareHatIn = null;
        _giveSpareHat();
      }
    }
    scraps.removeWhere((sc) => !sc.update(dt, size.x));
    hatFlights.removeWhere((hf) {
      final wasLanded = hf.landed;
      final alive = hf.update(dt);
      if (!wasLanded && hf.landed) {
        sound.play(Sfx.chomp, volume: 0.8);
        popups.add(
          _obtainPopup(
            '*CHOMP*',
            hf.to.dx + 20,
            hf.to.dy - 14,
            size: 13,
            font: GameText.deadpan,
          ),
        );
      }
      if (!alive) {
        // The bitten hat crumbles to dust.
        _spray(
          'soft_dot',
          hf.to,
          10,
          size.x * 0.03,
          40,
          160,
          tint: const Color(0xFF8C6133),
        );
      }
      return !alive;
    });
    _updateWind(dt);
    _updateAlvieMood(dt);
    if (_toastTimer > 0) {
      _toastTimer -= dt;
      if (_toastTimer <= 0) toast.value = null;
    }

    final frozenPhase =
        state == GameState.paused ||
        state == GameState.gamble ||
        state == GameState.victory;
    if (frozenPhase) return;

    // Slow-mo, sepia, letterbox, fever crossfade
    if (_killCam > 0) _killCam = math.max(0, _killCam - dt);
    if (flashWhite > 0) flashWhite = math.max(0, flashWhite - dt * 3);
    final wantScale = _killCam > 0
        ? 0.18
        : (isHighNoon
              ? Tuning.highNoonTimeScale
              : (_breathT > 0
                    ? _breathScale
                    : (tutorialStep == 1 ? 0.5 : 1.0)));
    timeScale +=
        (wantScale - timeScale) * math.min(1, dt * (_killCam > 0 ? 20 : 8));
    final gdt = dt * timeScale;
    if (_breathT > 0) _breathT = math.max(0, _breathT - dt);
    final sepiaWant = isFever
        ? 0.0
        : (isHighNoon ? 1.0 : (_breathT > 0 ? 0.6 : 0.0));
    sepia += (sepiaWant - sepia) * math.min(1, dt * 5);
    final lbWant =
        (_letterboxWanted || isHighNoon || _breathT > 0 || _killCam > 0)
        ? 1.0
        : 0.0;
    letterbox += (lbWant - letterbox) * math.min(1, dt * 7);
    feverBg += ((isFever ? 1 : 0) - feverBg) * math.min(1, dt * 4);
    if (vignette > 0 && realTime >= _redHold) {
      vignette = math.max(0, vignette - dt * 1.8);
    }
    if (shootPose > 0) shootPose -= dt;
    // Snap into the shooting pose fast, ease back to idle a little slower.
    _poseBlend = approach(
      _poseBlend,
      shootPose > 0 ? 1 : 0,
      dt,
      shootPose > 0 ? 0.018 : 0.085,
    );
    _pattyKick.update(dt);
    _pattyBlink.update(dt);
    _alvieStartle.update(dt);
    _alvieBlink.update(dt);
    _alvieParts
      ..mood = _alvieMood
      ..update(dt);
    if (_alvieUnimpressed > 0) {
      _alvieUnimpressed = math.max(0, _alvieUnimpressed - dt);
    }
    if (_alvieSlowBlink > 0) {
      _alvieSlowBlink = math.max(0, _alvieSlowBlink - dt);
    }
    _lindaBlink.update(dt);
    if (_alvieStretch > 0) _alvieStretch = math.max(0, _alvieStretch - dt);
    // Cat attention: whatever moves wins. A UFO or Linda beats gunfire;
    // with nothing going on he glances around now and then. He snaps toward
    // new movement and drifts back slowly, like a cat losing interest.
    double toLook(double x) => (x / math.max(1, size.x)) * 2 - 1;
    double? look;
    if (_ufo != null) {
      look = toLook(_ufo!.x);
    } else if (linda.visible) {
      look = toLook(linda.x);
    } else if (realTime - lastShotTime < 1.2) {
      look = toLook(_lastShotX);
    } else {
      _alvieGlanceT -= dt;
      if (_alvieGlanceT <= 0) {
        _alvieGlanceT = rand(4, 8);
        _alvieGlance = _rng.nextDouble() < 0.5 ? 0 : rand(-0.7, 0.7);
      }
      look = _alvieGlance;
    }
    final snapping = (look - _alvieLook).abs() > 0.3;
    _alvieLook = approach(_alvieLook, look, dt, snapping ? 0.14 : 0.5);
    _aim = approach(_aim, _aimTarget, dt, 1 / 30);
    _aimTarget *= math.exp(-dt * 4);
    if (frozen > 0) frozen = math.max(0, frozen - dt);
    // Counts down only during active play (paused time doesn't use it up).
    if (_freezeImmune > 0) _freezeImmune = math.max(0, _freezeImmune - dt);
    _updateShake(dt);

    debris.removeWhere((d) {
      final expired =
          !d.update(gdt) ||
          d.y > size.y + 80 ||
          d.x < -120 ||
          d.x > size.x + 120;
      if (expired) _recycleDebris(d);
      return expired;
    });
    for (final at in _dustQueue) {
      _spray(
        'soft_dot',
        at,
        2,
        size.x * 0.025,
        20,
        70,
        tint: const Color(0xFFD9B380),
      );
    }
    _dustQueue.clear();
    splats.removeWhere((s) {
      if (s.update(dt)) return false;
      _recycleSplat(s);
      return true;
    });
    popups.removeWhere((effect) {
      if (effect.update(dt)) return false;
      _recyclePopup(effect);
      return true;
    });
    // Floating text never piles up: in a busy moment only the newest few
    // stay (the oldest are already fading).
    final textCap = _busyScreen ? Tuning.busyPopups : Tuning.maxPopups;
    while (popups.length > textCap) {
      _recyclePopup(popups.removeAt(0));
    }
    banners.removeWhere((b) => !b.update(dt));
    // Stack new banners below any already on screen instead of overlapping.
    for (final b in banners) {
      if (b.placed) continue;
      b.placed = true;
      for (var tries = 0; tries < 4; tries++) {
        final clash = banners.any(
          (o) =>
              !identical(o, b) &&
              o.placed &&
              o.age < o.duration &&
              (o.y - b.y).abs() < 0.15,
        );
        if (!clash) break;
        b.shift += b.y > 0.7 ? -0.16 : 0.16;
      }
    }
    tracers.removeWhere((effect) {
      if (effect.update(dt)) return false;
      _recycleTracer(effect);
      return true;
    });
    flashes.removeWhere((effect) {
      if (effect.update(dt)) return false;
      _recycleMuzzleFlash(effect);
      return true;
    });
    for (final s in smudges) {
      s.life -= dt;
    }
    smudges.removeWhere((s) => s.life <= 0);
    for (final g in ranchGlobs) {
      g.age += dt;
      if (g.age > 25) g.opacity -= dt; // eventually it slides off on its own
    }
    ranchGlobs.removeWhere((g) => g.opacity <= 0.08);

    if (state == GameState.title ||
        state == GameState.intro ||
        state == GameState.boot) {
      _updateAttractMode(dt);
      _updateTargets(gdt);
      return;
    }
    if (state == GameState.gameOver) {
      if (_ratePromptIn != null) {
        _ratePromptIn = _ratePromptIn! - dt;
        if (_ratePromptIn! <= 0) {
          _ratePromptIn = null;
          if (overlays.isActive(ovReceipt) && !data.ratePromptDone) {
            // The platform's own review sheet, asked once, never filtered
            // or incentivised (App Store 5.6.1, Google Play policy). The OS
            // decides whether to show it (at most a few times a year).
            data.markRatePromptDone();
            storeReview().catchError((Object _) {});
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
      if (highNoonRemaining <= 0) {
        highNoonRemaining = 0;
        _quietUntil = realTime + 1.5; // let the quiet land before anyone talks
      }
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

    if (state == GameState.tutorial) {
      _updateTutorial(gdt);
    } else {
      _updateWave(gdt);
      _updateSpawning(gdt);
      _updateRevengeSalads(gdt);
      _updateIceCreamMachine(gdt);
    }
    _flushBufferedShot();
    if (_demoAutoFire && realTime - lastShotTime > (_demoSoak ? 0.3 : 0.45)) {
      final live = targets
          .where((t) => !t.dead && _isBurgerish(t) && t.y > size.y * 0.15)
          .toList();
      if (live.isNotEmpty) _fire(Offset(live.first.x, live.first.y));
      if (!_demoSoak && targets.where((t) => !t.dead).length < 4) {
        _spawn(TargetKind.classic);
      }
    }
    if (_demoFx) {
      lives = math.max(lives, 3);
      heat = 0;
      if (clogged) _unclog();
      final live = targets.where((t) => !t.dead && _isBurgerish(t)).toList();
      if (live.length < 6) {
        _spawn(
          live.length.isEven ? TargetKind.doubleBacon : TargetKind.classic,
        );
      }
      if (live.isNotEmpty) _fire(Offset(live.first.x, live.first.y));
    }
    if (_demoHuman) _updateHumanBot();
    if (_demoSoak) {
      if (clogged && realTime - _lastHazard > 1.5) _unclog();
      if (ranchGlobs.isNotEmpty && realTime - _lastHazard > 2.5) {
        ranchGlobs.clear();
      }
    }
    _updateTargets(gdt);
  }

  /// Time of day follows the story: the sun literally sets over a 10-wave standoff.
  void _updateSky(double dt) {
    final w =
        state == GameState.title ||
            state == GameState.intro ||
            state == GameState.boot
        ? 0
        : wave;
    final (bright, r, g, b, night) = switch (w) {
      <= 3 => (0.16, 1.0, 1.0, 1.0, 0.0), // bright, dusty High Noon
      // Lighter than they were: the light warms, it never buries a burger.
      <= 6 => (0.0, 1.0, 0.95, 0.85, 0.0), // warm Golden Hour
      <= 9 when afterHours => (0.0, 1.0, 1.0, 1.0, 0.0), // its own neon
      <= 9 => (0.0, 1.0, 0.87, 0.77, 0.0), // sunset, preserve sprite detail
      _ => (0.0, 1.0, 1.0, 1.0, 1.0), // Night Shift
    };
    final k =
        1 -
        math.exp(
          -dt * 1.0,
        ); // gentle, frame-rate independent lighting crossfade
    _skyBright += (bright - _skyBright) * k;
    _skyR += (r - _skyR) * k;
    _skyG += (g - _skyG) * k;
    _skyB += (b - _skyB) * k;
    _skyNight += (night - _skyNight) * k;
  }

  /// Every so often the wind kicks up and litter tumbles across the road.
  void _updateWind(double dt) {
    if (state == GameState.paused ||
        state == GameState.gamble ||
        state == GameState.victory) {
      return;
    }
    _windTimer -= dt;
    if (_windTimer > 0) return;
    _windTimer = rand(7, 13);
    _gust(1 + _rng.nextInt(3));
  }

  void _gust(int count) {
    if (_inAction) sound.play(Sfx.wind, volume: 0.4, rate: rand(0.85, 1.15));
    // (No loose fries: they read as a curly-fry target.)
    const litter = ['thrown_receipt', 'thrown_bag'];
    for (var i = 0; i < count; i++) {
      final sz = size.x * rand(0.08, 0.13);
      if (scraps.length >= 24) scraps.removeAt(0);
      scraps.add(
        Scrap(
          art[litter[_rng.nextInt(litter.length)]],
          -sz - i * 70.0,
          groundY - (groundY - horizonY) * rand(0.05, 0.75),
          sz,
          size.x / rand(2.4, 3.8),
        ),
      );
    }
  }

  /// Alvie comments on the chaos: terrified during bosses, hopping during
  /// FEVER-DREAM, asleep when Patty stops firing.
  void _updateAlvieMood(double dt) {
    _alvieEmoteTimer -= dt;
    if (_alvieEmoteTimer > 0) return;
    final r = _alvieRect;
    final head = Offset(r.center.dx + 12, r.top - 4);
    if (isFever) {
      _alvieBounce = 1;
      _alvieEmoteTimer = 0.55;
      if (_rng.nextDouble() < 0.4) {
        popups.add(
          _obtainPopup(
            '*tips hat*',
            head.dx,
            head.dy,
            size: 12,
            font: GameText.deadpan,
          ),
        );
      }
    } else if (state == GameState.boss) {
      _alvieEmoteTimer = 1.4;
      popups.add(
        _obtainPopup(
          _rng.nextBool() ? '!!' : '*hides*',
          head.dx,
          head.dy,
          color: const Color(0xFFFF6B4D),
          size: 14,
        ),
      );
    } else if (_inRun && realTime - lastShotTime > 6) {
      _alvieEmoteTimer = 1.3;
      popups.add(
        _obtainPopup(
          _rng.nextBool() ? 'z' : 'Zz',
          head.dx,
          head.dy,
          color: const Color(0xFFBFD8FF),
          size: 14,
          font: GameText.deadpan,
        ),
      );
    } else {
      _alvieEmoteTimer = 0.5;
    }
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
    // After hours the classic burger and the salad glow in the dark, at
    // the same apparent size (the glow is part of the sprite, and the
    // glowing salad is rounder than the soggy one).
    if (!const {
      TargetKind.boss,
      TargetKind.customer,
      TargetKind.iceCreamMachine,
      TargetKind.unplugSwitch,
    }.contains(kind)) {
      width *= _diff.size;
    }
    final glow = afterHours ? _glowSkin(asset) : null;
    if (glow != null && art.hasCustom(glow)) {
      width *= glow == 'glow_salad' ? 0.74 : 1.1;
      asset = glow;
    }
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

  static String? _glowSkin(String asset) => switch (asset) {
    'burger_classic' => 'glow_burger',
    'hazard_soggy_salad' => 'glow_salad',
    _ => null,
  };

  String? _feverAsset(TargetKind kind) => switch (kind) {
    TargetKind.classic ||
    TargetKind.miniSlider ||
    TargetKind.ninetyNine => 'fever_burger',
    TargetKind.doubleBacon => 'fever_burger_alt',
    TargetKind.boss => 'fever_double',
    _ => null,
  };

  void _applyLook(Target t) {
    t.asset = isFever ? (_feverAsset(t.kind) ?? t.lookAsset) : t.lookAsset;
  }

  /// While clogged, and for [Tuning.clearRecovery] after.
  bool get _clearingClog =>
      clogged || realTime - _unclogAt < Tuning.clearRecovery;
  double _unclogAt = -100;

  bool get _hazardActive =>
      clogged ||
      machineActive ||
      frozen > 0 ||
      ranchGlobs.any((g) => g.opacity > 0.3);

  /// Room for a special (ranch, ghost pepper, slider box): none already on
  /// screen, no hazard running or cooling down, and not mid-Fever.
  bool get _specialsClear =>
      !isFever && !_hazardBusy && !_specialOnScreen && _eventCalm;

  /// One special thing at a time: a hazard, a special target, an encounter
  /// (vending machine, rare sight, UFO, aliens, a story scene) or a boss.
  bool get _eventActive =>
      _hazardActive ||
      _specialOnScreen ||
      _isBossOnScreen ||
      wavePart == WavePart.bossWarning ||
      _encounterBusy();

  /// When the last special event was still going.
  double _lastEventAt = -100;

  /// Tests: which kinds of special event are under way right now (a
  /// hazard, a special target, an encounter). Bosses aren't counted: their
  /// own throws (a frozen gun, ranch on the lens) are part of the fight.
  @visibleForTesting
  Set<String> get debugEventsActive => {
    if (_hazardActive) 'hazard',
    if (_specialOnScreen) 'special',
    if (_encounterBusy()) 'encounter',
  };

  /// Tests: how see-through text over [box] is drawn right now.
  @visibleForTesting
  double debugSeeThrough(Rect box) => _seeThrough(box);

  /// Tests: the most live targets a regular wave lets on screen.
  @visibleForTesting
  int get debugTargetCap => _targetCap;

  /// The breather after an event has passed (longer on Casual): nothing
  /// new and special starts until then.
  bool get _eventCalm =>
      !_eventActive &&
      !_scenePending &&
      !_storyBusy &&
      realTime - _lastEventAt >= Tuning.eventGap * _diff.eventGap;

  bool get _specialOnScreen => targets.any(
    (t) =>
        !t.dead &&
        const {
          TargetKind.ranch,
          TargetKind.ghostPepper,
          TargetKind.sliderBox,
          TargetKind.miniSlider,
        }.contains(t.kind),
  );

  /// Recovery at the top of each wave (after Wave 1): spawns start sparse
  /// and reach the wave's pace over [Tuning.waveWarmUp] seconds.
  double get _warmUp {
    if (wave < 2 || wavePart != WavePart.regular) return 1;
    final k = (waveClock / Tuning.waveWarmUp).clamp(0.0, 1.0);
    return 1 + (Tuning.warmUpStart - 1) * (1 - k);
  }

  bool get _isBossOnScreen =>
      wavePart == WavePart.managersSpecial ||
      wavePart == WavePart.angryCustomer;

  /// Stampede: seconds until the second burger of a pair.
  double? _pairIn;

  /// Most live targets at once: the difficulty's cap in a regular wave;
  /// the Fever Dream, Supersize and Black Friday keep their full crowd.
  int get _targetCap =>
      (_isBossOnScreen || isFever || _mod(ShiftModifier.blackFriday))
      ? Tuning.maxTargets
      : math.min(Tuning.maxTargets, _diff.maxTargets + (supersized ? 1 : 0));

  void _updateSpawning(double dt) {
    if (_eventActive) _lastEventAt = realTime;
    if (inOutro ||
        wavePart == WavePart.bossWarning ||
        wavePart == WavePart.cleared) {
      return;
    }
    // Clearing a clog is mandatory, so nothing new arrives while you do
    // it, nor for a moment after (the spawn clock holds; no burst later).
    if (_clearingClog) return;
    // Nor while the intercom reads its line: it covers the upper road.
    if (intercom.value != null) return;
    // Stampede: the second burger of a pair, a beat after the first.
    if (_pairIn != null) {
      _pairIn = _pairIn! - dt;
      if (_pairIn! <= 0) {
        _pairIn = null;
        if (targets.where((t) => !t.dead).length < _targetCap) {
          _spawn(
            _rng.nextDouble() < 0.15
                ? TargetKind.doubleBacon
                : TargetKind.classic,
          );
        }
      }
    }
    _updateAssembly(dt);
    // Linda's abduction plays on a quiet road, so it can be seen; the
    // other alien scenes get a thinner line too.
    // The Story Director thins the line while a story moment plays:
    // a little while it builds, a trickle at the punchline.
    final stage = _storyStage;
    spawnTimer -=
        dt *
        (stage != StoryStage.none
            ? StoryDirector.spawnPace(stage)
            : (_storyUfoIn != null ? Tuning.lindaShowSpawn : 1));
    if (spawnTimer > 0) return;

    final base =
        _spawnInterval *
        (isFever ? Tuning.feverSpawn : 1) *
        (supersized ? Tuning.supersizeSpawn : 1);
    final activeCount = targets.where((t) => !t.dead).length;
    // Give dense normal waves a little breathing room; challenge modifiers
    // and Fever Dream deliberately retain their original pressure.
    final crowded =
        !_isBossOnScreen &&
        !isFever &&
        !supersized &&
        !_mod(ShiftModifier.blackFriday) &&
        activeCount >= _targetCap - 2;
    spawnTimer =
        (wavePart == WavePart.angryCustomer
            // Her throws are the fight: the line nearly stops.
            ? base * Tuning.customerSpawnEase
            : (_isBossOnScreen ? base * 2.4 : base * rand(0.8, 1.2))) *
        (crowded ? 1.15 : 1.0) *
        // A hazard in play (frozen gun, ranch on the lens, a clog, the ice
        // cream machine) is the challenge: the line slows while it lasts.
        (_hazardActive && !_isBossOnScreen ? Tuning.hazardSpawnEase : 1.0) *
        _rhythmPace *
        _warmUp;
    if (activeCount >= _targetCap) return;

    if (wavePart == WavePart.angryCustomer) {
      _spawn(
        _rng.nextDouble() < 0.7 ? TargetKind.classic : TargetKind.curlyFry,
      );
      return;
    }
    if (wavePart == WavePart.managersSpecial) {
      if (_firstShift) return _spawn(TargetKind.classic);
      // In the extended story the boss brings the place's idea along
      // (still one thing at a time: no hazards while it's up).
      if (storyExpansion && _rng.nextDouble() < Tuning.bossIdeaChance) {
        switch (propField.location) {
          case Location.motel:
            _spawnFloatie();
          case Location.grocery:
            _spawnLane();
          case Location.area57:
            _spawnScanned();
          // Mid-fight the line sends one at a time.
          case Location.factory:
            _roadBurger(lane: _rng.nextBool() ? -1 : 1);
          case Location.corporate:
            _roadBurger().flag = 'INTERN';
          case Location.mothership:
            _spawnZeroG();
          default:
            _spawn(TargetKind.classic);
        }
        return;
      }
      // No ranch on the lens while a boss is up: one threat at a time.
      final sides = [TargetKind.salad, TargetKind.curlyFry];
      _spawn(sides[_rng.nextInt(sides.length)]);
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

    if (_firstShift) {
      // One salad, on Wave 2, once things are rolling: the whole lesson.
      if (!_firstSaladSent && wave >= 2 && waveClock > 6) {
        // _spawn falls back to a burger when no clear lane exists, so the
        // salad only counts as sent once it's actually on screen.
        bool isSalad(Target t) => !t.dead && t.kind == TargetKind.salad;
        final before = targets.where(isSalad).length;
        _spawn(TargetKind.salad);
        if (targets.where(isSalad).length > before) {
          _firstSaladSent = true;
          // The picture does it: big, slow, gross, under a spotlight, with
          // the whole world in slow motion while it drifts in. No text.
          final salad = targets.lastWhere(isSalad);
          // Start it already on screen near the edge, so the beat lands on
          // the salad itself and not on empty sky.
          salad
            ..theSalad = true
            // Visibly off: a rotten, olive-brown cast over the fresh art.
            ..tint = const Color(0xFF5E5A1C)
            ..tintAmount = 0.42
            ..x = salad.speed > 0 ? size.x * 0.18 : size.x * 0.82
            ..speed = salad.speed * 0.55
            ..amplitude = 4
            ..frequency = 1.2;
          _breath(3.0, scale: 0.3);
        }
        return;
      }
      // Double Bacons (two hits) from Wave 2, once the salad lesson is
      // done: plain burgers alone made Wave 2 feel like Wave 1 again.
      final bacon = wave >= 3 ? 0.2 : (wave == 2 && _firstSaladSent ? 0.12 : 0);
      if (bacon > 0 && _rng.nextDouble() < bacon) {
        return _spawn(TargetKind.doubleBacon);
      }
      return _spawn(TargetKind.classic);
    }

    if (storyExpansion) return _spawnExpansion(activeCount);

    final rhythm = _rhythmOn ? wave : 0;
    if (rhythm == 7 && activeCount < _targetCap - 1) {
      // Stampede: a second burger follows each one a beat later (two at
      // once was a wall of burgers; staggered, it's a rhythm to read).
      _pairIn = Tuning.stampedeStagger;
    }

    // Unlocks follow the 10-wave table.
    final roll = _rng.nextDouble();
    var acc = 0.0;
    bool pick(double chance) => roll < (acc += chance);
    final saladChance = wave <= 1
        ? (saladsThisWave < 2 ? 0.1 : 0.0) // Wave 1: just 1-2 salads
        : (rhythm == 5
              ? 0.16
              : (wave <= 4
                    ? 0.10
                    : (wave <= 6 ? 0.11 : (wave <= 8 ? 0.12 : 0.14))));
    // Outlaw mixes in more specials, salads and Double Bacons (patterns,
    // not speed); Casual fewer.
    final osha =
        (_mod(ShiftModifier.oshaNightmare) ? 1.8 : 1.0) * _diff.specials;
    // One new idea per wave: ranch on 4, ghost peppers (Fever) on 5,
    // slider boxes on 6. Specials never stack on each other or a hazard.
    final calm = _specialsClear;
    if (wave >= 4 && calm && pick((wave >= 8 ? 0.08 : 0.055) * osha)) {
      return _spawn(TargetKind.ranch);
    }
    if (wave >= 5 &&
        calm &&
        pick((wave >= 8 ? 0.03 : 0.025) * _diff.specials)) {
      return _spawn(TargetKind.ghostPepper);
    }
    if (wave >= 2 && pick(0.05)) return _spawn(TargetKind.tumbleweed);
    if (pick(saladChance * math.sqrt(_diff.specials))) {
      return _spawn(TargetKind.salad);
    }
    if (wave >= 2 && pick(rhythm == 5 ? 0.14 : 0.08)) {
      return _spawn(TargetKind.curlyFry);
    }
    if (wave >= 2 && pick(Tuning.ninetyNineChance)) {
      return _spawn(TargetKind.ninetyNine);
    }
    if (wave >= Tuning.sliderBoxFromWave &&
        calm &&
        pick((wave >= 8 ? 0.04 : Tuning.sliderBoxChance) * _diff.specials)) {
      return _spawn(TargetKind.sliderBox);
    }
    // Double Trouble: half the burgers are Double Bacons, at a gentler pace.
    if (wave >= 3 &&
        pick(
          (wave >= 7 ? 0.3 : (rhythm == 3 ? 0.45 : 0.18)) *
              math.sqrt(_diff.specials),
        )) {
      return _spawn(TargetKind.doubleBacon);
    }
    _spawn(TargetKind.classic);
  }

  // ------------------------------------------------------------------
  // The extended story: one idea per place (Chapters 5-9)
  // ------------------------------------------------------------------

  /// The line under WAVE n in the extended story: the place's idea, named
  /// on its chapter's first wave (one new thing at a time).
  String? get _expansionRhythm => _aboard
      ? _mothershipRhythm
      : _chapterStep != 0
      ? null
      : switch (propField.location) {
          Location.motel => 'POOL FLOATS: POP THE FLOAT, THEN THE BURGER',
          Location.grocery => 'CHECKOUT LANES: LEFT, RIGHT, LEFT...',
          Location.area57 => 'SECURITY SCAN: THEY STOP AT THE SCANNER',
          Location.factory => 'ASSEMBLY LINE: BATCHES OF THREE',
          Location.corporate => 'BOARD MEETING: THEY ARRIVE IN FORMATION',
          _ => null,
        };

  /// The Mothership names its idea when it arrives (Wave 28), not on its
  /// first wave: Departure and Classified Cargo are just burgers.
  String? get _mothershipRhythm => _zeroG && _chapterStep == 2
      ? "ZERO GRAVITY: AIM WHERE THEY'RE GOING"
      : null;

  int _assemblyLeft = 0;
  double _assemblyIn = 0;
  bool _assemblyLeftSide = false;
  int _laneNext = 0;

  /// The extended story's line: the place's own idea, plus a few of the
  /// regulars. A place's first wave keeps the old specials out, so the new
  /// idea has the stage to itself.
  void _spawnExpansion(int activeCount) {
    final step = _chapterStep;
    final roll = _rng.nextDouble();
    var acc = 0.0;
    bool pick(double chance) => roll < (acc += chance);
    final calm = _specialsClear;
    final sp = _diff.specials;
    if (step >= 1 && calm && pick(0.04 * sp)) {
      return _spawn(TargetKind.ranch);
    }
    if (step >= 1 && calm && pick(0.02 * sp)) {
      return _spawn(TargetKind.ghostPepper);
    }
    if (step >= 2 && calm && pick(0.03 * sp)) {
      return _spawn(TargetKind.sliderBox);
    }
    if (pick(0.12 * math.sqrt(sp))) return _spawn(TargetKind.salad);
    if (pick(0.07)) return _spawn(TargetKind.curlyFry);
    if (pick(Tuning.ninetyNineChance)) return _spawn(TargetKind.ninetyNine);
    final idea = _rng.nextDouble();
    switch (propField.location) {
      case Location.motel when idea < Tuning.floatieChance:
        return _spawnFloatie();
      case Location.grocery when idea < Tuning.laneChance:
        return _spawnLane();
      case Location.area57 when idea < Tuning.scanChance:
        return _spawnScanned();
      case Location.factory when activeCount < _targetCap - 2:
        return _startAssembly();
      case Location.corporate
          when activeCount < _targetCap - 2 && idea < Tuning.formationChance:
        return _spawnFormation();
      case Location.mothership when _zeroG && idea < Tuning.zeroGChance:
        return _spawnZeroG();
      default:
        break;
    }
    _spawn(
      step >= 1 && _rng.nextDouble() < 0.22 * math.sqrt(sp)
          ? TargetKind.doubleBacon
          : TargetKind.classic,
    );
  }

  /// A classic burger down the road. [lane]: -1 left, 1 right, null beside
  /// Patty at random.
  Target _roadBurger({TargetKind kind = TargetKind.classic, int? lane}) {
    final w = size.x;
    final isDouble = kind == TargetKind.doubleBacon;
    final t =
        _makeTarget(
            kind,
            TargetSprites.of(kind).normal,
            w * (isDouble ? 0.3 : 0.25),
            motion: Motion.road,
            hp: isDouble ? 2 : 1,
          )
          ..startX = lane == null
              ? vanishX + rand(-w * 0.04, w * 0.04)
              : vanishX + lane * w * 0.05
          ..endX = lane == null ? _besidePatty() : w / 2 + lane * w * 0.31
          ..duration = 5.2 / _speed * (isDouble ? 1.2 : 1) / pace;
    t
      ..x = t.startX
      ..y = horizonY
      ..scale = t.minScale;
    targets.add(t);
    return t;
  }

  /// A classic lobbed in from one side on a gentle arc.
  Target _lobBurger({
    required bool fromLeft,
    double flightScale = 1,
    double y0 = -1,
    double apex = -1,
  }) {
    final w = size.x, h = size.y;
    const kind = TargetKind.classic;
    final width = w * 0.25;
    final t = _makeTarget(
      kind,
      TargetSprites.of(kind).normal,
      width,
      motion: Motion.lob,
    );
    _launchLob(
      t,
      x0: fromLeft ? -width * 0.6 : w + width * 0.6,
      y0: y0 >= 0 ? y0 : h * rand(0.3, 0.45),
      x1: _besidePatty(),
      apexY: _safeTop + (apex >= 0 ? apex : h * rand(0.2, 0.32)),
      flight: 3.7 / _speed / pace * flightScale,
    );
    t
      ..spin = (_rng.nextBool() ? 1 : -1) * rand(0.6, 1.5)
      ..z = 12;
    targets.add(t);
    return t;
  }

  /// Mothership, zero gravity: a burger down the road that sways and bobs
  /// on a slow, steady sine (see the update loop). Same taps as ever.
  void _spawnZeroG() => _roadBurger().zeroG = true;

  /// Motel: a burger on a pool float, slow and bobbing. Two hits: the float
  /// first (PFFFT), then the burger.
  void _spawnFloatie() {
    final t = _lobBurger(
      fromLeft: _rng.nextBool(),
      flightScale: Tuning.floatieFlight,
    );
    t
      ..floatie = true
      ..hp = 2
      ..tauntUsed =
          true // far too relaxed to taunt
      ..spin *= 0.4;
    spawnTimer *= Tuning.floatieRest; // two taps: a little more room
  }

  /// The extended story's hidden encounters, found by shooting the right
  /// thing at the right moment.
  void _storyKill(Target t) {
    switch (t.flag) {
      case 'INTERN':
        _lindaFound(
          'award.unpaid_internship',
          'UNPAID INTERNSHIP',
          'You fired the intern. Corporate approves.',
        );
      case 'VP' || 'CFO' || 'HR':
        _formationDown.add(t.flag!);
        if (_formationDown.length == 3) {
          _lindaFound(
            'award.restructuring',
            'RESTRUCTURING',
            'The whole leadership team, in one meeting.',
          );
        }
    }
    if (t.scanAt >= 0 && !t.scanned && t.progress >= t.scanAt) {
      _lindaFound(
        'award.tampering',
        'TAMPERING WITH EVIDENCE',
        'Blasted a burger mid-scan. Area 57 saw nothing.',
      );
    }
  }

  /// Which of the current formation's executives are down.
  final Set<String> _formationDown = {};

  static const _chapterAwards = {
    Chapter.motel: (
      'award.chapter_motel',
      'CHECKED OUT',
      'Survived the Questionable Vacation.',
    ),
    Chapter.grocery: (
      'award.chapter_grocery',
      'PRICE CHECK',
      'Cleaned up aisle five. And four. And six.',
    ),
    Chapter.area57: (
      'award.chapter_area57',
      'NEED TO KNOW',
      'Absolutely nothing suspicious happened.',
    ),
    Chapter.factory: (
      'award.chapter_factory',
      'QUALITY CONTROL',
      'Shut down the Burger Factory.',
    ),
    Chapter.corporate: (
      'award.chapter_corporate',
      'HOSTILE TAKEOVER',
      'Corporate got its word.',
    ),
    Chapter.mothership: (
      'award.chapter_mothership',
      'CONTAINED',
      'The Final Pickle. Story complete. (For now.)',
    ),
  };

  /// A chapter cleared for the first time: its achievement, and whatever
  /// it earns (outfit, alien accessory, condiment weapon). All free.
  void _chapterRewards(Chapter c) {
    final award = _chapterAwards[c];
    if (award != null) _lindaFound(award.$1, award.$2, award.$3);
    _checkOutfits();
    for (final w in Weapon.values.where((w) => w.earnedBy == c)) {
      _announce(
        'WEAPON EARNED: ${w.title.toUpperCase()}',
        'Equip it in the shop. Free, forever.',
        news: true,
      );
    }
    for (final a in AlienAccessory.values.where((a) => a.earnedBy == c)) {
      _announce(
        'FOR THE ALIENS: ${a.title.toUpperCase()}',
        'Dress them up in the shop.',
        news: true,
      );
    }
  }

  void _popFloatie(Target t, Offset p) {
    if (storyExpansion) {
      _lindaFound(
        'award.no_lifeguard',
        'NO LIFEGUARD ON DUTY',
        'Popped a pool floatie. The little one is fine.',
      );
    }
    t
      ..floatie = false
      ..hp = 1;
    t.hitReact(p.dx);
    t.freeze = 0.04; // hit-stop
    _flashTarget(t);
    _weaponSplat(p, 0.4);
    popups.add(
      _obtainPopup(
        'PFFFT!',
        t.x,
        t.y - 34,
        color: const Color(0xFFFF80B0),
        size: 20,
      ),
    );
    sound.play(Sfx.foilRip, volume: 0.6, rate: 1.5);
    haptics.splat();
  }

  /// Grocery: the checkout lanes, strictly left, right, left, right.
  void _spawnLane() {
    final left = _laneNext.isEven;
    _laneNext++;
    _roadBurger(lane: left ? -1 : 1).flag = left ? 'LANE 1' : 'LANE 2';
  }

  /// Area 57: a burger that stops at the security scanner for a beat.
  void _spawnScanned() {
    final dbl = _chapterStep >= 1 && _rng.nextDouble() < 0.25;
    _roadBurger(kind: dbl ? TargetKind.doubleBacon : TargetKind.classic)
      ..scanAt = Tuning.scanAt
      ..scanHold = Tuning.scanHold;
  }

  /// Factory: a batch of three, evenly spaced down one lane.
  void _startAssembly() {
    _assemblyLeftSide = !_assemblyLeftSide;
    _assemblyLeft = Tuning.assemblyBatch - 1;
    _assemblyIn = Tuning.assemblyGap;
    _roadBurger(lane: _assemblyLeftSide ? -1 : 1);
    spawnTimer *= Tuning.assemblyRest; // then the line rests
  }

  void _updateAssembly(double dt) {
    if (_assemblyLeft <= 0) return;
    if (!storyExpansion ||
        (state != GameState.playing && state != GameState.boss)) {
      _assemblyLeft = 0;
      return;
    }
    _assemblyIn -= dt;
    if (_assemblyIn > 0) return;
    _assemblyLeft--;
    _assemblyIn = Tuning.assemblyGap;
    if (targets.where((t) => !t.dead).length < _targetCap) {
      _roadBurger(lane: _assemblyLeftSide ? -1 : 1);
    }
  }

  /// Corporate: the board arrives in formation. Three at once from one
  /// side, landing one after another.
  void _spawnFormation() {
    _formationDown.clear();
    final fromLeft = _rng.nextBool();
    final h = size.y;
    const titles = ['VP', 'CFO', 'HR'];
    for (var i = 0; i < 3; i++) {
      _lobBurger(
          fromLeft: fromLeft,
          flightScale: 1 + i * Tuning.formationStagger,
          y0: h * (0.3 + i * 0.07),
          apex: h * (0.2 + i * 0.06),
        )
        ..flag = titles[i]
        ..tauntUsed = true; // they're in a meeting
    }
    spawnTimer *= Tuning.formationRest;
  }

  /// Area 57's scanner: a soft green line across the road where burgers
  /// stop. Steady (no flashing).
  void _drawScanner(Canvas canvas) {
    if (!storyExpansion || propField.location != Location.area57) return;
    final at = Tuning.scanAt;
    final y = horizonY + (groundY - horizonY) * math.pow(at, 1.4).toDouble();
    final cx = vanishX + (size.x / 2 - vanishX) * at;
    final half = size.x * 0.17;
    final glow = Paint()
      ..color = const Color(0x557CFF8A)
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    final line = Paint()
      ..color = const Color(0xCC7CFF8A)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(cx - half, y), Offset(cx + half, y), glow);
    canvas.drawLine(Offset(cx - half, y), Offset(cx + half, y), line);
    final post = Paint()..color = const Color(0xFF4A4E56);
    for (final x in [cx - half - 6, cx + half + 6]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, y - 14), width: 8, height: 34),
          const Radius.circular(3),
        ),
        post,
      );
    }
  }

  bool _isBurgerish(Target t) =>
      t.kind.isBurger || t.kind == TargetKind.sliderBox;

  /// Salads drift into the natural tapping lane, but never within 60px of a
  /// burger, so every salad hit is the player's own greedy thumb.
  double? _saladLaneY(double saladRadius) {
    for (var i = 0; i < 8; i++) {
      final y = size.y * rand(0.40, 0.62);
      final clear = targets.every(
        (t) =>
            t.dead ||
            !_isBurgerish(t) ||
            (t.y - y).abs() >= Tuning.saladGap + saladRadius + t.radius,
      );
      if (clear) return y;
    }
    return null;
  }

  void _spawn(TargetKind kind) {
    data.save.discover('target.${kind.name}'); // Handbook: first sighting
    if (_inAction &&
        const {
          TargetKind.ghostPepper,
          TargetKind.ninetyNine,
          TargetKind.sliderBox,
        }.contains(kind)) {
      alvieSay(AlvieMoment.rareEnemy);
    }
    final w = size.x, h = size.y;
    final fromLeft = _rng.nextBool();
    switch (kind) {
      case TargetKind.classic:
      case TargetKind.doubleBacon:
        final isDouble = kind == TargetKind.doubleBacon;
        final asset = TargetSprites.of(kind).normal;
        final width = w * (isDouble ? 0.3 : 0.25);
        // Double Bacon Melts stomp down the road; classics mostly arc across the sky.
        final roadRun = isDouble
            ? _rng.nextDouble() < 0.75
            : _rng.nextDouble() < 0.3;
        if (roadRun) {
          final t =
              _makeTarget(
                  kind,
                  asset,
                  width,
                  motion: Motion.road,
                  hp: isDouble ? 2 : 1,
                )
                ..startX = vanishX + rand(-w * 0.04, w * 0.04)
                ..endX = _besidePatty()
                ..duration = 5.2 / _speed * (isDouble ? 1.2 : 1) / pace;
          t
            ..x = t.startX
            ..y = horizonY
            ..scale = t.minScale;
          targets.add(t);
        } else {
          final t = _makeTarget(
            kind,
            asset,
            width,
            motion: Motion.lob,
            hp: isDouble ? 2 : 1,
          );
          // Same flight time as before, but the peak is always on screen
          // (that's where classics do their Pickle Taunt).
          _launchLob(
            t,
            x0: fromLeft ? -width * 0.6 : w + width * 0.6,
            y0: h * rand(0.3, 0.45),
            x1: _besidePatty(),
            apexY: _safeTop + h * rand(0.2, 0.32),
            flight: 3.7 / _speed / pace,
          );
          t
            ..spin =
                (_rng.nextBool() ? 1 : -1) *
                rand(0.6, 1.5) // slow, goofy spin
            ..z = 12;
          targets.add(t);
        }
      case TargetKind.curlyFry:
        // Fast sine-wave zip across the upper third, with a sparkle trail.
        final width = w * 0.2;
        final t =
            _makeTarget(kind, 'golden_curly_fry', width, motion: Motion.zip)
              ..speed =
                  w /
                  rand(0.95, 1.3) *
                  (fromLeft ? 1 : -1) *
                  pace *
                  (0.9 + 0.1 * _speed)
              ..baseY = math.max(
                _hudTop + 72 + width * 0.5,
                h * rand(0.24, 0.38),
              )
              ..amplitude = 22
              ..frequency = 9
              ..z = 14;
        t
          ..x = fromLeft ? -width : w + width
          ..y = t.baseY
          ..spin = fromLeft ? 9 : -9;
        targets.add(t);
      case TargetKind.salad:
        // Slow drift right into the tapping lane: maximum bait. Run one's
        // single salad is bigger, so nobody can miss it.
        final width = w * (_firstShift && !_firstSaladSent ? 0.36 : 0.27);
        final img = art['hazard_soggy_salad'];
        final radius = (width + width * img.height / img.width) / 4;
        final lane = _saladLaneY(radius);
        if (lane == null) {
          return _spawn(TargetKind.classic); // no fair gap right now
        }
        saladsThisWave += 1;
        final t =
            _makeTarget(kind, 'hazard_soggy_salad', width, motion: Motion.zip)
              ..speed =
                  w /
                  rand(6.0, 7.5) *
                  (fromLeft ? 1 : -1) *
                  (wave >= 7 ? 1.25 : 1)
              ..baseY = lane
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
              ..duration = math.max(3.0, 4.8 / _speed) / pace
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
              ..baseY = state == GameState.title
                  ? math.min(horizonY + 30, _pattyFeet - _pattyHeight - width)
                  : groundY - (groundY - horizonY) * rand(0.3, 0.7)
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
      case TargetKind.sliderBox:
        // A takeout box lobbed high: pops open at the top of its arc (or when shot).
        final width = w * 0.24;
        final t = _makeTarget(kind, 'slider_box', width, motion: Motion.lob);
        _launchLob(
          t,
          x0: fromLeft ? -width * 0.6 : w + width * 0.6,
          y0: h * rand(0.35, 0.48),
          x1: w * rand(0.3, 0.7),
          apexY: _safeTop + h * rand(0.14, 0.26),
          flight: 3.4 / _speed / pace,
        );
        t
          ..spin = (fromLeft ? 1 : -1) * 0.8
          ..z = 12;
        targets.add(t);
      case TargetKind.ninetyNine:
        // The 99¢ Special: a small bargain burger that zips past. Bonus gold.
        final width = w * 0.17;
        final t = _makeTarget(kind, 'burger_classic', width, motion: Motion.zip)
          ..speed = w / rand(1.6, 2.1) * (fromLeft ? 1 : -1) * pace
          ..baseY = h * rand(0.3, 0.5)
          ..amplitude = 18
          ..frequency = 5
          ..z = 13
          ..flag = '99¢';
        t
          ..x = fromLeft ? -width : w + width
          ..y = t.baseY
          ..spin = 0;
        targets.add(t);
      case TargetKind.miniSlider:
        break; // born from a Slider Stampede box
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
    _moveTargets(dt);
    _keepBelowHud();
  }

  /// Bottom edge of the top HUD panel (score, hats, pause): the panel is
  /// drawn from [_hudTop] - 8 to [_hudTop] + 100, across the full width,
  /// below the notch / status bar ([safeArea]). Sizes are fixed canvas
  /// pixels, so the system text scale doesn't move it.
  double get _hudBottom {
    var bottom = _hudTop + 104;
    // The intercom panel is opaque too: while it's up, it's HUD.
    if (intercom.value != null) {
      bottom = math.max(bottom, (intercomBottom ?? safeArea.top + 240) + 6);
    }
    return bottom;
  }

  @visibleForTesting
  double get debugHudBottom => _hudBottom;

  /// The highest a target's centre may go and keep its whole sprite (with
  /// its glow and squash) below the HUD.
  double _ceilingFor(Target t) => _hudBottom + t.baseHeight * t.scale * 0.6 + 6;

  /// Nothing is ever played behind the HUD: every live target is held below
  /// it, whatever its motion (a lob peaks there instead, a zip or a walker
  /// rides lower). Exceptions: debris and the UFO's held victim, which
  /// aren't targets you need to shoot, and a machine still dropping in.
  void _keepBelowHud() {
    for (final t in targets) {
      if (t.dead || t.kind == TargetKind.debris) continue;
      if (identical(t, _ufoVictim)) continue;
      if (t.motion == Motion.fixed && t.dropHeight > 0) continue;
      final top = _ceilingFor(t);
      switch (t.motion) {
        case Motion.zip:
          t.baseY = math.max(t.baseY, top + t.amplitude);
        case Motion.patrol:
        case Motion.fixed:
          t.baseY = math.max(t.baseY, top + 8);
        case Motion.lob:
          if (t.y < top && t.vy < 0) t.vy = 0; // peaks here instead
        case Motion.road:
          break;
      }
      if (t.y < top) t.y = top;
    }
  }

  void _moveTargets(double dt) {
    final w = size.x;
    _movingTargets = true;
    for (final t in targets) {
      if (t.dead) {
        t.updateDeath(dt);
        continue;
      }
      t.updateAnimation(dt);
      if (t.freeze > 0) {
        t.freeze -= dt; // hit-stop
        if (t.flash > 0) t.flash = math.max(0, t.flash - dt * 25);
        continue;
      }
      t.age += dt;
      if (t.flash > 0) {
        t.flash = math.max(0, t.flash - dt * 25); // ~40ms white flash
      }
      // Mustard: the burger wades through it at reduced speed.
      final mdt = t.mustard > 0 ? dt * Tuning.mustardSpeed : dt;
      if (t.mustard > 0) {
        t.mustard = math.max(0, t.mustard - dt);
        if (t.mustard == 0 && t.tint == _mustardTint) t.tintAmount = 0;
      }
      if (t.kind == TargetKind.ghostPepper) {
        t.tintAmount = 0.25 + 0.2 * math.sin(t.age * 20);
      }

      switch (t.motion) {
        case Motion.road:
          // Area 57: a stop at the security scanner (a free shot).
          if (t.scanAt >= 0 && !t.scanned && t.progress >= t.scanAt) {
            t.scanHold -= mdt;
            if (t.scanHold > 0) {
              t.poseLift = 0;
              t.poseStretch = 1;
              continue;
            }
            t.scanned = true;
          }
          t.progress = math.min(1, t.progress + mdt / t.duration);
          final p = t.progress;
          final eased = math.pow(p, 1.4).toDouble();
          // Each kind has its own gait (see motion.dart): classics bounce
          // unevenly, Double Bacons hop heavily and land hard, sliders
          // skitter, bosses stomp.
          final gait = roadGait(t.kind, t.age, t.gaitPhase, t.gaitRate, p);
          final gallop = gait.lift;
          t.poseLift = gallop;
          t.poseStretch = gait.stretch;
          t.poseTilt = gait.tilt;
          t.x = t.startX + (t.endX - t.startX) * p;
          t.y = horizonY + (groundY - horizonY) * eased - gallop;
          t.scale = t.minScale + (1 - t.minScale) * p;
          t.z = 2 + p * 10;
          if (p >= 1) _reachedPatty(t);
        case Motion.lob:
          // Pickle Taunt: classics hang at the top of their arc and stick a
          // pickle out. The pause must be seen, so it only happens in the
          // open middle of the screen (an arc's true peak can sit right at
          // the edge): the burger stops dead there and that becomes its peak.
          if (t.kind == TargetKind.classic &&
              !t.tauntUsed &&
              t.vy > -Tuning.tauntApexSpeed &&
              t.x > size.x * 0.2 &&
              t.x < size.x * 0.8 &&
              t.y > _safeTop + t.radius &&
              state != GameState.tutorial) {
            _startTaunt(t);
          }
          if (t.kind == TargetKind.sliderBox && t.vy >= 0) {
            _popSliderBox(t, shot: false); // pops open mid-air
            continue;
          }
          final hang = t.taunting ? Tuning.tauntHang : 1.0;
          if (t.taunting) {
            // The Pickle Taunt has to read: a little hop, the pickle, then
            // a dead-still smug hold, tilted at Patty. Nothing else.
            t.tauntT -= dt;
            final e = Tuning.tauntWindow - t.tauntT;
            const hopTime = 0.24;
            t.hopY = e < hopTime ? math.sin(e / hopTime * math.pi) * 14 : 0;
            t.poseStretch = e < hopTime
                ? 1 + 0.05 * math.sin(e / hopTime * math.pi)
                : 1;
            t.poseTilt = 0;
            final smug = t.x < size.x / 2 ? 0.14 : -0.14;
            t.rotation = approach(t.rotation, smug, dt, 0.04);
            if (t.tauntT <= 0) _endTaunt(t);
          } else {
            t.rotation += t.spin * dt;
            final air = airGait(t.kind, t.age, t.gaitPhase, t.gaitRate);
            t.poseStretch = air.stretch;
            t.poseTilt = air.tilt;
          }
          t.vy += t.gravity * mdt * hang;
          t.x += t.vx * mdt * hang;
          t.y += t.vy * mdt * hang;
          if (t.vy > 0 && t.y >= groundY) _reachedPatty(t);
          if (t.x < -400 || t.x > w + 400) {
            t.dead = true; // off-screen cleanup
            t.deathStyle = null;
          }
        case Motion.zip:
          t.x += t.speed * mdt; // mustard slows the 99¢ Special too
          t.y = t.baseY + math.sin(t.age * t.frequency) * t.amplitude;
          if (t.kind == TargetKind.curlyFry &&
              _rng.nextDouble() < 0.6 &&
              debris.length < _debrisBudget) {
            debris.add(
              _obtainDebris(
                art['soft_dot'],
                t.x,
                t.y,
                size.x * 0.025,
                tint: const Color(0xFFFFE07A),
                speedMin: 10,
                speedMax: 60,
                life: 0.45,
              ),
            ); // sparkle trail
          }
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
          // Walkers slow down and turn around instead of bouncing off an
          // invisible wall; each has its own stride, and leans into it.
          if (t.speed == 0) {
            t.speed = t.vx.abs();
            t.flingDir = t.vx >= 0 ? 1 : -1; // heading
          }
          if (!t.leaving) {
            if (t.x < w * 0.22) t.flingDir = 1;
            if (t.x > w * 0.78) t.flingDir = -1;
          }
          t.vx = approach(t.vx, t.flingDir * t.speed, dt, 0.22);
          t.x += t.vx * dt;
          final pace = t.speed == 0 ? 0.0 : (t.vx.abs() / t.speed);
          final cycle = t.age * 1.45 * t.gaitRate + t.gaitPhase;
          final hop = math.pow(math.sin(math.pi * (cycle % 1)).abs(), 0.8);
          t.y = t.baseY - hop * 8 * pace * MotionPrefs.scale;
          t.rotation =
              (t.vx / math.max(1, t.speed)) * 0.06 +
              math.sin(cycle * math.pi * 2) * 0.03 * MotionPrefs.scale;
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
        // A lazy drift, not a dodge: easy to follow with a thumb.
        t.swirlX = math.cos(t.age * 2.4 + t.swirlPhase) * Tuning.feverSwirl;
        t.swirlY =
            math.sin(t.age * 3.1 + t.swirlPhase) * Tuning.feverSwirl * 0.7;
      } else if (t.zeroG) {
        // Zero gravity: a steady sway and a gentle bob, bigger up close.
        final reach = size.x * Tuning.zeroGSway * t.scale;
        final a = t.age * Tuning.zeroGRate + t.swirlPhase;
        t.swirlX = math.sin(a) * reach;
        t.swirlY =
            -size.y * Tuning.zeroGFloat * t.scale * (1 + math.sin(a * 0.5));
      } else {
        final k = decay60(0.9, dt);
        t.swirlX *= k;
        t.swirlY *= k;
      }
    }
    _movingTargets = false;
    targets.removeWhere((t) => t.finished); // off-screen / finished cleanup
    if (_spawnQueue.isNotEmpty) {
      targets.addAll(_spawnQueue);
      _spawnQueue.clear();
    }
  }

  // ------------------------------------------------------------------
  // Burger mechanics: Pickle Taunt, Foil Rip, Slider Stampede, 99¢ Special
  // ------------------------------------------------------------------

  // ------------------------------------------------------------------
  // Daily Special & outfits
  // ------------------------------------------------------------------

  RunTally get runTally => RunTally(
    wave: wave,
    burgers: kills.entries
        .where((e) => e.key.isBurger)
        .fold(0, (sum, e) => sum + e.value),
    fries: kills[TargetKind.curlyFry] ?? 0,
    bestStreak: bestStreak,
    saladsShot: saladsShot,
    pettyCrits: pettyCrits,
    miniSliders: kills[TargetKind.miniSlider] ?? 0,
    ninetyNines: kills[TargetKind.ninetyNine] ?? 0,
  );

  /// Marks a single-run Daily Special as done the moment its goal is met.
  /// (Build-up goals are counted by GameData.) Claimed on the menu.
  void _checkDaily() {
    if (!_inRun || state == GameState.tutorial) return;
    final special = data.dailySpecial;
    if (special == null || data.dailyClaimed || data.dailyComplete) return;
    if (!special.isMet(runTally)) return;
    data.completeDailySpecial();
    sound.play(Sfx.tipJar);
    haptics.success();
    _announce(
      "TODAY'S SPECIAL: DONE!",
      '${special.title} · claim +${data.dailyReward} gold on the menu',
    );
  }

  /// Free outfits unlock as you play.
  void _checkOutfits() {
    for (final o in data.checkOutfits()) {
      sound.play(Sfx.alvieMeow);
      _announce(
        'OUTFIT UNLOCKED: ${o.title.toUpperCase()}',
        'Equip it in the shop. 100% free.',
        news: true,
      );
    }
  }

  // ------------------------------------------------------------------
  // Interactive props
  // ------------------------------------------------------------------

  void _hitProp(Prop prop, Offset p, {bool chain = false}) {
    final hit = propField.hit(prop, p);
    final c = prop.rect.center;
    final w = size.x;
    // Debris flies away from where the shot came from.
    final dir = p - muzzle;
    final a = math.atan2(-dir.dy, dir.dx);
    void fly(
      String asset,
      int n,
      double sz, {
      Color? tint,
      double lo = 160,
      double hi = 420,
    }) {
      for (var i = 0; i < n && debris.length < 200; i++) {
        debris.add(
          Debris(
            art[asset],
            p.dx,
            p.dy,
            sz * rand(0.7, 1.3),
            tint: tint,
            speedMin: lo,
            speedMax: hi,
            angleMin: a - 0.9,
            angleMax: a + 0.9,
            life: 1.1,
          )..weigh(_debrisWeight(asset, tint)),
        );
      }
    }

    switch (prop.kind) {
      case PropKind.vehicle:
        sound.play(Sfx.metalHit, pan: _pan(p.dx), rate: rand(0.9, 1.1));
        if (_rng.nextDouble() < 0.3) {
          sound.play(
            Sfx.carHorn,
            pan: _pan(p.dx),
            volume: 0.6,
            rate: rand(0.9, 1.1),
          );
        }
        fly(
          'fx_foil',
          4,
          w * 0.035,
          tint: const Color(0xFFB07A52),
        ); // rusty metal
        if (prop.hp == prop.kind.hp - 1) {
          sound.play(
            Sfx.glassBreak,
            pan: _pan(p.dx),
            volume: 0.6,
          ); // the first hit takes a window
          _spray(
            'soft_dot',
            p,
            10,
            w * 0.02,
            150,
            400,
            tint: const Color(0xFFD6ECF5),
          );
        }
      case PropKind.window:
        sound.play(Sfx.glassBreak, pan: _pan(p.dx), volume: 0.8);
        _spray(
          'soft_dot',
          p,
          10,
          w * 0.02,
          150,
          420,
          tint: const Color(0xFFD6ECF5),
        );
        fly('fx_twig', 4, w * 0.05);
      case PropKind.sign:
        sound.play(Sfx.woodBreak, pan: _pan(p.dx));
        fly('fx_twig', 8, w * 0.06);
      case PropKind.cactus:
        sound.play(Sfx.propHit, pan: _pan(p.dx));
        _spray(
          'soft_dot',
          p,
          7,
          w * 0.03,
          120,
          320,
          tint: const Color(0xFF6F9A45),
        );
        _spray(
          'soft_dot',
          p,
          4,
          w * 0.015,
          120,
          300,
          tint: const Color(0xFFDDE8B0),
        ); // spines
      case PropKind.barrel:
        sound.play(Sfx.woodBreak, pan: _pan(p.dx), volume: 0.6, rate: 1.3);
        _spray(
          'soft_dot',
          p,
          6,
          w * 0.03,
          80,
          260,
          tint: const Color(0xFFB3160F),
        ); // it leaks
      case PropKind.tumbleweed:
        sound.play(Sfx.twigSnap, pan: _pan(p.dx));
        fly('fx_twig', 10, w * 0.05);
    }
    if (!chain) _weaponMark(prop, p);
    haptics.tap();
    if (!hit.broke) {
      if (prop.kind == PropKind.cactus && !chain) {
        popups.add(
          _obtainPopup(
            'Ow.',
            p.dx,
            p.dy - 20,
            size: 13,
            font: GameText.deadpan,
          ),
        );
      }
      return;
    }

    // ---- Broken ----
    if (!chain) {
      popups.add(
        _obtainPopup(
          prop.kind.shout,
          c.dx,
          prop.rect.top - 10,
          color: const Color(0xFFFFCC4D),
          size: 18,
        ),
      );
    }
    switch (prop.kind) {
      case PropKind.vehicle:
        sound.play(Sfx.thud, pan: _pan(p.dx), rate: 0.7);
        _shakeLight(6);
        fly(
          'fx_foil',
          10,
          w * 0.045,
          tint: const Color(0xFF8C5A3A),
          lo: 220,
          hi: 620,
        );
        _spray(
          'soft_dot',
          c,
          14,
          w * 0.06,
          40,
          160,
          tint: const Color(0xFF55504A),
        ); // smoke
      case PropKind.window:
        sound.play(Sfx.woodBreak, pan: _pan(p.dx), rate: 0.8);
        fly('fx_twig', 12, w * 0.07, lo: 200, hi: 560); // planks everywhere
        _spray(
          'soft_dot',
          c,
          10,
          w * 0.04,
          40,
          140,
          tint: const Color(0xFFBFA27A),
        ); // dust
        if (_rng.nextDouble() < 0.35) {
          const finds = [
            'COUPON: 10% OFF NOTHING',
            'A SOGGY RECEIPT',
            'ONE (1) RIDE TICKET',
          ];
          popups.add(
            Popup(
              finds[_rng.nextInt(finds.length)],
              c.dx,
              prop.rect.top - 34,
              size: 12,
              font: GameText.deadpan,
            ),
          );
          _addScore(0, 1, c);
        }
      case PropKind.sign:
        fly('fx_twig', 10, w * 0.07, lo: 200, hi: 520);
      case PropKind.cactus:
        _spray(
          'soft_dot',
          c,
          12,
          w * 0.035,
          150,
          420,
          tint: const Color(0xFF6F9A45),
        );
      default:
        break;
    }
    _addScore(10, prop.kind.coins, Offset(c.dx, prop.rect.top));
    for (var i = 0; i < prop.kind.coins && debris.length < _debrisBudget; i++) {
      debris.add(
        _obtainDebris(
          art['icon_greasy_gold'],
          c.dx,
          c.dy,
          w * 0.05,
          speedMin: 220,
          speedMax: 420,
          angleMin: 0.3 * math.pi,
          angleMax: 0.7 * math.pi,
          life: 0.9,
        ),
      );
    }
    sound.play(Sfx.coin, pan: _pan(p.dx));
    final found = propField.rollCollectible(
      prop,
      data.save.handbookDiscoveries.toSet(),
    );
    if (found != null && data.save.discover(found.saveId)) {
      sound.play(Sfx.tipJar, pan: _pan(p.dx));
      haptics.success();
      _announce('COLLECTIBLE FOUND!', found.title, news: true);
    }
    data.save.discover(
      'scenery.${prop.kind.name}',
    ); // Handbook: property damage
    _leaveRubble(prop);
    _propDestroyed(prop);
    if (!chain) _propReaction();
    if (prop.kind.explodes) _propBlast(prop);
  }

  /// Floating dust (and fireflies) thins out over the middle of the screen,
  /// where the burgers are, and stays full toward the edges.
  double _edgeWeight(double x) {
    if (size.x <= 0) return 1;
    final off = ((x / size.x) - 0.5).abs();
    final t = ((off - 0.16) / 0.24).clamp(0.0, 1.0);
    return 0.3 + 0.7 * t * t * (3 - 2 * t);
  }

  /// Where a sound sits left-to-right: gentle, so nothing leaves one ear.
  double _pan(double x) => size.x > 0
      ? ((x / size.x) * 2 - 1).clamp(-1.0, 1.0) * Tuning.panWidth
      : 0;

  /// Each weapon marks the scenery its own way: the six-shooter leaves a
  /// hole (see PropField.hit), the cannon a fat ketchup splat, the repeater
  /// a mustard drip, and the spatula strikes sparks.
  void _weaponMark(Prop prop, Offset p) {
    if (prop.kind == PropKind.tumbleweed) return;
    final w = size.x;
    void stain(String asset, double scale, Color c) {
      stains.add(
        Stain(
          art[asset],
          p.dx,
          p.dy,
          w * scale,
          c,
          detached: () => prop.broken,
        ),
      );
      if (stains.length > 30) stains.removeAt(0);
    }

    switch (weapon) {
      case Weapon.ketchupCannon:
        stain('splat_ketchup', 0.09, const Color(0xFFA80D0A));
      case Weapon.mustardRepeater:
        stain('splat_mustard', 0.05, const Color(0xFFE6B40D));
      case Weapon.goldenSpatula:
        _spray(
          'soft_dot',
          p,
          6,
          w * 0.012,
          220,
          520,
          tint: const Color(0xFFFFD86B),
        );
        if (prop.kind != PropKind.vehicle) {
          sound.play(Sfx.metalHit, volume: 0.35, rate: rand(1.5, 1.7));
        }
      case Weapon.relishScattergun:
        stain('splat_mustard', 0.06, const Color(0xFF6DAF3A));
      case Weapon.secretSauceSprayer:
        stain('splat_ketchup', 0.05, const Color(0xFFD9692A));
      case Weapon.rustySixShooter:
        break;
    }
  }

  /// A broken prop's leftovers settle at its base for a while.
  void _leaveRubble(Prop prop) {
    if (_effectsTier == 0) return;
    final r = prop.rect;
    final w = size.x;
    void leave(
      String asset,
      int n,
      double sz, {
      Color? tint,
      bool glint = false,
    }) {
      for (var i = 0; i < n; i++) {
        if (rubble.length >= Tuning.rubbleMax) rubble.removeAt(0);
        rubble.add(
          Rubble(
            art[asset],
            r.left + r.width * rand(0.05, 0.95),
            r.bottom - rand(0, r.height * 0.06),
            sz * rand(0.7, 1.2),
            tint: tint,
            glint: glint,
          ),
        );
      }
    }

    const glass = Color(0xFFD6ECF5);
    switch (prop.kind) {
      case PropKind.vehicle:
        leave('fx_foil', 4, w * 0.04, tint: const Color(0xFF8C5A3A));
        leave('soft_dot', 4, w * 0.014, tint: glass, glint: true);
      case PropKind.window:
        leave('fx_twig', 4, w * 0.05);
        leave('soft_dot', 5, w * 0.014, tint: glass, glint: true);
      case PropKind.sign:
        leave('fx_twig', 5, w * 0.055);
      case PropKind.cactus:
        leave('soft_dot', 4, w * 0.03, tint: const Color(0xFF6F9A45));
      case PropKind.barrel:
        leave('fx_twig', 3, w * 0.045, tint: const Color(0xFF8A4A2A));
      case PropKind.tumbleweed:
        break;
    }
  }

  /// Lifetime property-damage tally and its achievements.
  void _propDestroyed(Prop prop) {
    data.bump(Stat.propsDestroyed);
    final total = data.stat(Stat.propsDestroyed);
    _lindaFound(
      'award.property_damage',
      'PROPERTY DAMAGE',
      'Your first casualty: the scenery.',
    );
    if (total >= 25) {
      _lindaFound(
        'award.insurance_nightmare',
        'INSURANCE NIGHTMARE',
        '25 things destroyed.',
      );
    }
    if (total >= 100) {
      _lindaFound(
        'award.financial_liability',
        'FINANCIAL LIABILITY',
        '100 things destroyed.',
      );
    }
    if (prop.kind == PropKind.vehicle) {
      _lindaFound(
        'award.not_my_truck',
        'NOT MY TRUCK',
        'That pickup had sentimental value.',
      );
    }
    if (propField.location == Location.countyFair) {
      final fair = data.save.getInt('yp.fairPropsDestroyed') + 1;
      data.save.setInt('yp.fairPropsDestroyed', fair);
      if (fair >= 5) {
        _lindaFound(
          'award.fairground_menace',
          'FAIRGROUND MENACE',
          'Banned from the fair. Probably.',
        );
      }
    }
  }

  static const _lindaDamageLines = [
    "THAT WASN'T IN THE BUDGET.",
    "I'M NOT APPROVING THAT.",
    'PLEASE SUBMIT A DAMAGE REPORT.',
    "I DIDN'T SEE ANYTHING.",
  ];

  /// Someone usually has an opinion about the property damage.
  void _propReaction() {
    if (linda.visible && linda.line == null && _rng.nextDouble() < 0.35) {
      var line = _lindaDamageLines[_rng.nextInt(_lindaDamageLines.length)];
      if (line == _lastLindaDamage) {
        line =
            _lindaDamageLines[(_lindaDamageLines.indexOf(line) + 1) %
                _lindaDamageLines.length];
      }
      _lastLindaDamage = line;
      linda
        ..line = line
        ..lineT = 1.8;
      return;
    }
    if (_rng.nextDouble() < 0.4) alvieSay(AlvieMoment.propBroken);
  }

  String? _lastLindaDamage;

  /// Remembers which locations this player has seen (for "Road Trip").
  void _visitLocation(Location l) {
    data.save.discover('location.${l.name}');
    final seen = data.save.handbookDiscoveries;
    if (Location.classic.every((x) => seen.contains('location.${x.name}'))) {
      _lindaFound(
        'award.road_trip',
        'ROAD TRIP',
        'Drive-Thru, gas station, county fair.',
      );
    }
  }

  /// Ketchup barrels go up in a condiment fireball: nearby burgers are
  /// splatted and nearby barrels get set off a beat later.
  void _propBlast(Prop prop) {
    _alvieStartled(0.8);
    final c = prop.rect.center;
    final radius =
        size.x *
        Tuning.barrelBlastRadius *
        (_mod(ShiftModifier.oshaNightmare) ? Tuning.oshaBlastScale : 1);
    _chain += 1;
    _splat('splat_ketchup', c, 1.4);
    _spray(
      'soft_dot',
      c,
      18,
      size.x * 0.05,
      250,
      700,
      tint: const Color(0xFFC8160F),
    );
    for (var i = 0; i < 10 && debris.length < 200; i++) {
      debris.add(
        Debris(
          art['fx_twig'],
          c.dx,
          c.dy,
          size.x * rand(0.05, 0.09),
          speedMin: 260,
          speedMax: 680,
        ),
      ); // staves
    }
    _shakeLight(8);
    sound.play(Sfx.ranchSplat, rate: 0.6);
    sound.play(Sfx.burgerSplat, rate: 0.7);
    haptics.bossHit();
    const blastable = {
      TargetKind.classic,
      TargetKind.doubleBacon,
      TargetKind.curlyFry,
      TargetKind.tumbleweed,
      TargetKind.miniSlider,
      TargetKind.ninetyNine,
      TargetKind.sliderBox,
      TargetKind.ranch,
    };
    var splatted = 0;
    for (final t in targets.toList()) {
      if (t.dead || !blastable.contains(t.kind)) continue;
      if ((Offset(t.x, t.y) - c).distance > radius + t.radius) continue;
      if (t.kind == TargetKind.sliderBox) {
        _popSliderBox(t, shot: true);
      } else {
        _destroy(t, Offset(t.x, t.y), label: 'BLAST!');
        if (t.kind.isBurger) splatted++;
      }
    }
    if (splatted >= 3) {
      _lindaFound(
        'award.extra_ketchup',
        'EXTRA KETCHUP',
        '3 burgers, 1 barrel.',
      );
    }
    // Only barrels keep the chain going; anything else just takes a hit.
    for (final other in propField.near(c, radius)) {
      if (other == prop) continue;
      _chainQueue.add((other, other.kind.explodes ? 0.18 : 0.08));
    }
    _chainAt = c;
  }

  Offset _chainAt = Offset.zero;

  void _updateChain(double dt) {
    if (_chainQueue.isEmpty) {
      // The dust settles: one shout for the whole chain.
      if (_chain >= 2) {
        popups.add(
          _obtainPopup(
            'CHAIN REACTION x$_chain!',
            size.x / 2,
            _chainAt.dy - 70,
            color: const Color(0xFFFF7A1A),
            size: 24,
          ),
        );
        alvieSay(AlvieMoment.streak);
      }
      _chain = 0;
      return;
    }
    final due = <Prop>[];
    for (var i = _chainQueue.length - 1; i >= 0; i--) {
      final (prop, t) = _chainQueue[i];
      if (t - dt <= 0) {
        due.add(prop);
        _chainQueue.removeAt(i);
      } else {
        _chainQueue[i] = (prop, t - dt);
      }
    }
    for (final prop in due) {
      if (prop.broken) continue;
      if (prop.kind.explodes) prop.hp = 1; // the blast sets it off
      _hitProp(prop, prop.rect.center, chain: true);
    }
  }

  /// Text never hides a live target: a banner or speech bubble with a
  /// target behind it fades back to [Tuning.textOverTarget].
  double _seeThrough(Rect box) {
    if (!_inAction) return 1;
    for (final t in targets) {
      if (t.dead || t.kind == TargetKind.customer) continue;
      if (box.overlaps(
        Rect.fromCircle(center: Offset(t.x, t.y - t.hopY), radius: t.radius),
      )) {
        return Tuning.textOverTarget;
      }
    }
    return 1;
  }

  void _drawAlvieBubble(Canvas canvas) {
    final tp = _alvieBubble;
    if (tp == null || _alvieLineT <= 0 || alvieSays.value == null) return;
    final r = _alvieRect;
    final box = Rect.fromLTWH(
      math.max(6, r.left + 6),
      r.top - tp.height - 44,
      tp.width + 16,
      tp.height + 12,
    );
    final a = (_alvieLineT / 0.25).clamp(0.0, 1.0) * _seeThrough(box);
    // Pops in from his mouth with a little overshoot, so the eye catches it.
    final pop = (_alvieBubbleAge / 0.22).clamp(0.0, 1.0);
    final grow = pop >= 1 || MotionPrefs.scale == 0
        ? 1.0
        : Curves.easeOutBack.transform(pop) * 0.6 + 0.4;
    final popped = grow != 1;
    if (popped) {
      final tip = Offset(r.center.dx, r.top + 6);
      canvas.save();
      canvas.translate(tip.dx, tip.dy);
      canvas.scale(grow);
      canvas.translate(-tip.dx, -tip.dy);
    }
    _paintAlvieBubble(canvas, tp, r, box, a);
    if (popped) canvas.restore();
  }

  void _paintAlvieBubble(
    Canvas canvas,
    TextPainter tp,
    Rect r,
    Rect box,
    double a,
  ) {
    final paint = Paint()..color = Color.fromRGBO(250, 240, 215, 0.95 * a);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(10)),
      paint,
    );
    final tail = Path()
      ..moveTo(box.left + 20, box.bottom)
      ..lineTo(box.left + 34, box.bottom)
      ..lineTo(r.center.dx, r.top + 6)
      ..close();
    canvas.drawPath(tail, paint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(10)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Color.fromRGBO(60, 36, 16, a),
    );
    canvas.saveLayer(
      box.inflate(2),
      Paint()..color = Color.fromRGBO(0, 0, 0, a),
    );
    tp.paint(canvas, box.topLeft + const Offset(8, 6));
    canvas.restore();
  }

  void _demoWreckStep() {
    final left = propField.props
        .where((p) => !p.broken && p.spec.backdropRect == null)
        .toList();
    if (left.isEmpty) return;
    final p = left.first;
    _hitProp(p, p.rect.center + Offset(rand(-8, 8), rand(-8, 8)));
    Future<void>.delayed(const Duration(milliseconds: 700), _demoWreckStep);
  }

  /// Throws [t] on a ballistic arc from (x0, y0) that peaks at [apexY] and
  /// lands on the ground at x1 after exactly [flight] seconds.
  void _launchLob(
    Target t, {
    required double x0,
    required double y0,
    required double x1,
    required double apexY,
    required double flight,
  }) {
    apexY = math.max(apexY, _ceilingFor(t)); // never behind the HUD
    final rise = math.max(20.0, y0 - apexY);
    final fall = math.max(20.0, groundY - apexY);
    final g = math
        .pow((math.sqrt(2 * rise) + math.sqrt(2 * fall)) / flight, 2)
        .toDouble();
    t
      ..gravity = g
      ..x = x0
      ..y = y0
      ..vx = (x1 - x0) / flight
      ..vy = -math.sqrt(2 * g * rise);
  }

  /// Where a burger finishes its run: beside Patty, never on her face.
  /// (The desert's horizon sits at her hat line, so arriving above her would
  /// erase the road. Same arrival height and timing; it just comes in at her
  /// side, so the thumb that stops it never covers her.)
  double _besidePatty() {
    final w = size.x;
    final side = _rng.nextBool() ? 1 : -1;
    return w / 2 + side * w * rand(0.26, 0.36);
  }

  /// Below the HUD and the intercom banner.
  double get _safeTop => _hudTop + 40;

  void _startTaunt(Target t) {
    t
      ..tauntUsed = true
      ..taunting = true
      ..vy = math
          .min(t.vy, 0) // a real hang: it falls on from rest
      ..tauntT = Tuning.tauntWindow;
    if (!isFever) t.asset = TargetSprites.pickleTaunt.normal;
    // Unwind any tumble so the smug tilt never spins the long way round.
    t.rotation = math.atan2(math.sin(t.rotation), math.cos(t.rotation));
    sound.play(Sfx.pickleTaunt, volume: 0.7);
  }

  void _endTaunt(Target t) {
    t
      ..taunting = false
      ..hopY = 0
      ..scale = 1;
    _applyLook(t);
  }

  /// Tapped mid-taunt: PETTY CRIT. Double points, bonus gold, and a very sad burger.
  void _pettyCrit(Target t, Offset p) {
    t.taunting = false;
    t.hopY = 0;
    pettyCrits += 1;
    sound.play(Sfx.kaChing, volume: 0.8);
    popups.add(
      _obtainPopup(
        'PETTY CRIT!',
        t.x,
        t.y - 60,
        color: const Color(0xFFFFCC4D),
        size: 28,
      ),
    );
    sound.play(Sfx.highNoonWhistle, volume: 0.5, rate: 1.4);
    haptics.bossHit();
    _shakeLight(5);
    _destroy(
      t,
      p,
      pointsMult: Tuning.pettyCritMultiplier,
      bonusGold: Tuning.pettyCritGold,
      corpse: TargetSprites.pickleTaunt.defeated,
    );
  }

  /// Double Bacon, hit 1: the foil rips off and the burger panics.
  void _ripFoil(Target t, Offset p) {
    t.cracked = true;
    t.hp -= 1;
    t.hitReact(p.dx); // knocked back away from the shot, then settles
    t.lookAsset = TargetSprites.of(t.kind).assetFor(TargetLook.damaged);
    _applyLook(t);
    t.freeze = 0.04; // hit-stop
    _flashTarget(t);
    t.progress = math.max(0, t.progress - weapon.knockback);
    if (t.motion == Motion.lob) t.vy -= weapon.knockback * 3000;
    for (var i = 0; i < 12 && debris.length < _debrisBudget; i++) {
      debris.add(
        _obtainDebris(
          art['fx_foil'],
          t.x + rand(-20, 20),
          t.y + rand(-20, 20),
          size.x * rand(0.03, 0.06),
          speedMin: 220,
          speedMax: 620,
          angleMin: 0,
          angleMax: math.pi,
        ),
      );
    }
    _weaponSplat(p, 0.5);
    popups.add(
      _obtainPopup(
        'FOIL RIPPED!',
        t.x,
        t.y - 34,
        color: const Color(0xFFE0E6F5),
        size: 20,
      ),
    );
    sound.play(Sfx.foilRip, volume: 0.8);
    sound.play(Sfx.burgerSplat, volume: 0.5, rate: 1.2);
    haptics.splat();
  }

  /// Slider Stampede: the box pops open and 3 fast mini sliders charge Patty.
  void _popSliderBox(Target t, {required bool shot}) {
    if (t.dead) return;
    if (shot) {
      final reward = t.kind.reward;
      _addScore(reward.$1 * multiplier, reward.$2, Offset(t.x, t.y));
      _record(t.kind, reward.$1 * multiplier);
    }
    t.rotation = 0;
    t.kill(DeathStyle.boxOpen);
    popups.add(
      _obtainPopup(
        'POP!',
        t.x,
        t.y - 40,
        color: const Color(0xFFFF3B1F),
        size: 34,
      ),
    );
    sound.play(Sfx.boxPop);
    _spray(
      'soft_dot',
      Offset(t.x, t.y),
      8,
      size.x * 0.05,
      80,
      240,
      tint: const Color(0xFFEDE3CF),
    );
    final group = _nextGroup++;
    final width = size.x * 0.13;
    // Two sliders per box through Wave 10 (three made the finale a slider
    // lottery); three only in Night Shift.
    final count = wave > finalWave
        ? Tuning.slidersPerBox
        : Tuning.slidersPerBox - 1;
    for (var i = 0; i < count; i++) {
      const gravity = 520.0;
      final m = _makeTarget(
        TargetKind.miniSlider,
        'slider_mini',
        width,
        motion: Motion.lob,
      )..gravity = gravity;
      final flight = rand(2.4, 2.8) / _speed / pace;
      // Land beside Patty, not on her face (where the thumb would go).
      final x1 = size.x * const [0.2, 0.8, 0.31][i % 3] + rand(-14, 14);
      m
        ..x = t.x + (i - 1) * width * 0.6
        ..y = t.y
        ..vx = (x1 - t.x) / flight
        ..vy = (groundY - t.y - 0.5 * gravity * flight * flight) / flight
        ..spin = rand(-4, 4)
        ..z = 13
        ..group = group
        ..tauntUsed = true
        // They hop out and hang by the box, then charge one at a time:
        // readable, and each one can be picked off before it launches.
        ..freeze = Tuning.sliderHang + i * Tuning.sliderStagger;
      _spawnQueue.add(m);
    }
  }

  void _reachedPatty(Target t) {
    if (t.dead) return;
    if (_demoHuman && _inAction) {
      final why = [
        if (isFever) 'F',
        if (ranchGlobs.isNotEmpty) 'R',
        if (clogged) 'C',
        if (frozen > 0) 'Z',
        if (machineActive) 'M',
        if (supersized) 'S',
      ].join();
      if (_botHits.length >= 1000) _botHits.removeAt(0);
      _botHits.add('w$wave:${t.kind.name}${why.isEmpty ? '' : '/$why'}');
      _lastHitAge = t.age;
    }
    if (state == GameState.tutorial) {
      // Tutorial burgers get a do-over instead of costing a hat.
      t.kill(DeathStyle.fade);
      if (tutorialStep == 1) _startTutorialStep(1);
      return;
    }
    if (t.kind == TargetKind.miniSlider && !_stampedesThatHit.add(t.group)) {
      // The stampede already got her once: the rest just splat.
      t.kill();
      _splat('splat_ketchup', Offset(t.x, groundY), 0.6);
      return;
    }
    // She can't shoot while clogged: whatever reaches her then (or just
    // after she clears it) splats on the counter instead of costing a hat.
    if (clogged || realTime - _unclogAt < Tuning.clogGrace) {
      t.kill();
      _splat('splat_ketchup', Offset(t.x, groundY), 0.8);
      return;
    }
    // Watching the story never costs a hat: the punchline (and a moment
    // after it) splats on the counter instead.
    if (_storyGrace && t.kind != TargetKind.boss) {
      t.kill();
      _splat('splat_ketchup', Offset(t.x, groundY), 0.8);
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
    } else if (t.kind == TargetKind.doubleBacon) {
      cause = DeathCause.doubleBacon;
    } else if (t.kind == TargetKind.miniSlider ||
        t.kind == TargetKind.ninetyNine) {
      cause = DeathCause.slider;
    } else {
      cause = DeathCause.classic;
    }
    _loseLife(cause);
  }

  // ------------------------------------------------------------------
  // Input (from the Flutter Listener in main.dart)
  // ------------------------------------------------------------------

  void pointerDown(Offset screenP, {int? pointer}) {
    final p = _toScene(screenP);
    if (_backgrounded) return;
    if (_dismissPostcard()) return;
    if (pointer != null) {
      if (_activePointer != null) {
        // A second finger while the first is still down: alternating
        // thumbs overlap all the time, so it fires like any other tap.
        // With ranch on the lens one finger owns the gesture (scrub vs
        // shot), so extra fingers are ignored there, as before.
        if (ranchGlobs.any((g) => g.opacity > 0.1)) return;
      } else {
        _activePointer = pointer;
      }
    }
    // Burgers finish their run beside Patty, right by Alvie: a tap on one
    // shoots it; only a tap on Alvie himself pets him.
    if (_alvieRect.contains(p) &&
        _canPetAlvie &&
        (!_inRun || _targetAt(p) == null)) {
      _petAlvie();
      return;
    }
    if (!_inRun) return;
    final pause = _pauseCenter;
    if ((screenP - pause).distance < 34) {
      if (gameOverCountdown == null) this.pause();
      return;
    }
    if (gameOverCountdown != null) return;
    if (ranchGlobs.any((g) => g.opacity > 0.1)) {
      // Gesture priority: with ranch on the lens, a touch only becomes a shot
      // if it lifts quickly without moving. Swipes ONLY scrub.
      _pendingTapAt = p;
      _pendingTapTime = _gestureClock.elapsedMicroseconds / 1000000;
      _pendingTapTravel = 0;
      return;
    }
    // A tap on a target always shoots it, even in front of Linda or the
    // vending machine; only a tap on empty space talks to them.
    if (_targetAt(p) != null ||
        (!_tapVending(p) && !_tapLinda(p) && !_tapRareWitness(p))) {
      _fire(p, allowBuffer: true);
    }
  }

  void pointerUp(Offset p, {int? pointer}) {
    if (pointer != null && pointer != _activePointer) return;
    _activePointer = null;
    final tap = _pendingTapAt;
    _pendingTapAt = null;
    if (tap == null || !_inRun || gameOverCountdown != null) return;
    final quick =
        _pendingTapTravel < 12 &&
        _gestureClock.elapsedMicroseconds / 1000000 - _pendingTapTime < 0.3;
    final onRanch = ranchGlobs.any((g) => g.opacity > 0.1 && g.contains(tap));
    if (quick &&
        !onRanch &&
        (_targetAt(tap) != null ||
            (!_tapVending(tap) && !_tapLinda(tap) && !_tapRareWitness(tap)))) {
      _fire(tap, allowBuffer: true);
    }
  }

  /// Windshield-wiper your thumb across the ranch to clear it.
  void pointerMove(Offset p, Offset delta, {int? pointer}) {
    if (pointer != null && pointer != _activePointer) return;
    if (!_inRun) return;
    _pendingTapTravel += delta.distance;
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
          if (!data.save.handbookDiscoveries.contains(
            LindaDocument.missingRanch.key,
          )) {
            _ranchLead = true;
          }
          haptics.tap();
        }
      }
    }
    if (!scrubbed) return;
    if (smudges.length >= 96) smudges.removeAt(0);
    smudges.add(Smudge(p - delta, p, 26));
    _scrubSound += distance;
    if (_scrubSound > 80) {
      _scrubSound = 0;
      sound.play(Sfx.wiperScrub, volume: 0.7, rate: rand(0.85, 1.2));
    }
    if (ranchGlobs.every((g) => g.opacity <= 0.1)) {
      popups.add(
        _obtainPopup(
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

  void _flushBufferedShot() {
    final p = _bufferedShot;
    if (p == null) return;
    final age = (_gestureClock.elapsedMicroseconds / 1000000) - _bufferedShotAt;
    if (!_inRun ||
        _backgrounded ||
        gameOverCountdown != null ||
        clogged ||
        frozen > 0 ||
        ranchGlobs.any((g) => g.opacity > 0.1) ||
        age > 0.09) {
      _bufferedShot = null;
      _bufferedTarget = null;
      return;
    }
    if (realTime - lastShotTime >= weapon.cooldown) {
      final intended = _bufferedTarget;
      _bufferedShot = null;
      _bufferedTarget = null;
      // Never redirect a queued tap to a different enemy.
      final target = _targetAt(p);
      if (target != null && identical(target, intended)) {
        _fire(p);
      }
    }
  }

  void _fire(Offset p, {bool allowBuffer = false}) {
    final remaining = weapon.cooldown - (realTime - lastShotTime);
    if (remaining > 0) {
      if (allowBuffer &&
          remaining <= _shotBufferWindow &&
          !clogged &&
          frozen <= 0 &&
          !ranchGlobs.any((g) => g.opacity > 0.1)) {
        final target = _targetAt(p);
        if (target == null || !target.kind.isBurger) return;
        _bufferedTarget = target;
        _bufferedShot = p;
        _bufferedShotAt = _gestureClock.elapsedMicroseconds / 1000000;
      }
      return;
    }
    _bufferedShot = null;
    _bufferedTarget = null;
    _shotGap = realTime - lastShotTime;
    lastShotTime = realTime;
    _shotHeat += 1; // the Story Director reads how hard she's shooting
    _lastShotX = p.dx;

    if (frozen > 0) {
      if (realTime - _lastFrozenPopup < 0.7) return; // no popup pile-ups
      _lastFrozenPopup = realTime;
      popups.add(
        _obtainPopup(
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
      // Tapping the gun is how you unclog (a shake still helps, unannounced).
      _registerUnclog(1 / Tuning.tapsToUnclog);
      return;
    }

    // Presentation only: preserve cooldowns, damage and economy.
    final (shotGain, pitchScale, poseDuration, recoil) = switch (weapon) {
      Weapon.rustySixShooter => (0.9, 1.0, 0.10, 9.0),
      Weapon.ketchupCannon => (1.0, 0.86, 0.14, 13.0),
      Weapon.mustardRepeater => (0.76, 1.12, 0.075, 5.5),
      Weapon.goldenSpatula => (0.95, 0.94, 0.13, 11.0),
      Weapon.relishScattergun => (1.0, 0.8, 0.13, 12.0),
      Weapon.secretSauceSprayer => (0.7, 1.2, 0.07, 5.0),
    };
    sound.play(
      weapon == Weapon.goldenSpatula ? Sfx.spatulaClang : Sfx.revolver,
      volume: shotGain,
      rate: weapon.soundRate * pitchScale,
    );
    haptics.shot(weapon);
    shootPose = poseDuration;
    final chest = Offset(size.x / 2, _pattyFeet - _pattyHeight * 0.6);
    _aimTarget = math
        .atan2(p.dx - chest.dx, chest.dy - p.dy)
        .clamp(-0.14, 0.14);
    _pattyKick.impulse(recoil * MotionPrefs.scale);
    final m = muzzle;
    flashes.add(
      _obtainMuzzleFlash(
        art['soft_dot'],
        m,
        size.x * 0.2 * (weapon == Weapon.ketchupCannon ? 1.6 : 1),
        isFever ? _neon() : weapon.flashColor,
      ),
    );
    // The shot lights the ground around Patty and, more softly, where it
    // lands. Each weapon its own light: the cannon's big red bloom, the
    // repeater's quick yellow flicks, the spatula's warm gold.
    final (lightR, lightLife) = switch (weapon) {
      Weapon.rustySixShooter => (0.34, 0.14),
      Weapon.ketchupCannon => (0.46, 0.22),
      Weapon.mustardRepeater => (0.26, 0.09),
      Weapon.goldenSpatula => (0.38, 0.2),
      Weapon.relishScattergun => (0.36, 0.16),
      Weapon.secretSauceSprayer => (0.26, 0.09),
    };
    final lightColor = isFever ? _neon() : weapon.flashColor;
    if (_effectsTier > 0) {
      // Keyed: rapid fire holds one steady glow instead of strobing.
      lights.add(
        m,
        size.x * lightR,
        lightColor,
        life: lightLife,
        key: 'muzzle',
      );
      lights.add(
        p,
        size.x * lightR * 0.55,
        lightColor,
        life: lightLife * 1.3,
        strength: 0.55,
        key: 'impact',
      );
    }
    if (weapon == Weapon.mustardRepeater && !isFever) {
      // Messy squeeze-bottle arcs that droop with gravity.
      tracers.add(
        _obtainTracer(m, p, const Color(0xFFFFD21A), 5, sag: 46, life: 0.26),
      );
      _spray(
        'soft_dot',
        Offset((m.dx + p.dx) / 2, (m.dy + p.dy) / 2 + 30),
        2,
        size.x * 0.02,
        20,
        80,
        tint: const Color(0xFFFFD21A),
      );
    } else {
      tracers.add(
        _obtainTracer(
          m,
          p,
          isFever ? _neon() : weapon.flashColor,
          weapon == Weapon.goldenSpatula
              ? 8
              : (weapon == Weapon.ketchupCannon ? 6 : 2.5),
        ),
      );
    }
    if (weapon == Weapon.rustySixShooter && debris.length < _debrisBudget) {
      // Brass shell casing: ejects, bounces on the dirt, tink-tink, puff of dust.
      debris.add(
        _obtainDebris(
          art['fx_casing'],
          m.dx - 14,
          m.dy + 24,
          12,
          speedMin: 170,
          speedMax: 260,
          angleMin: 0.3 * math.pi,
          angleMax: 0.46 * math.pi,
          life: 1.6,
          bounceY: _pattyFeet - 6,
          onBounce: (x, y) {
            sound.play(Sfx.casingTink, volume: 0.5, rate: rand(0.9, 1.3));
            _dustQueue.add(Offset(x, y)); // added after the debris loop
          },
        ),
      );
    }
    _shakeLight(weapon.shake);

    final hit = _targetAt(p);
    if (_hitGoldenBun(p)) {
      // Bonus target handled without a miss penalty.
    } else if (hit != null) {
      _noteAimSave(hit, p);
      _hit(hit, p);
    } else {
      // Props only catch shots that missed every target.
      final prop = _inAction ? propField.hitTest(p) : null;
      if (prop != null) {
        _hitProp(prop, p);
      } else {
        _missed(p);
      }
    }

    // Clog heat meter: sustained fire builds pressure
    if (weapon.canClog) {
      heat += weapon.heatPerShot;
      if (heat >= 1 && _inAction) {
        // One idea at a time: the gun doesn't clog in Waves 1-2.
        if (_hazardBusy ||
            wave < Tuning.clogFromWave ||
            !_eventCalm ||
            _encounterBusy()) {
          heat = 0.97; // chaos cooldown: the clog waits its turn
        } else {
          _clog();
        }
      }
    }
  }

  static const _mustardTint = Color(0xFFE6C619);
  double _perkShownAt = -9;
  bool _clanging = false;

  /// Each paid weapon's identity, applied on a kill: the Mustard Repeater
  /// slows the crowd around it, the Golden Spatula shoves it back.
  /// Hazards (salads, the customer) are never affected.
  void _weaponSplash(Target dead) {
    if (_clanging) return; // a CLANG kill doesn't CLANG again
    if (weapon == Weapon.relishScattergun) {
      _relishPop(dead);
      return;
    }
    final mustard = weapon == Weapon.mustardRepeater;
    final spatula = weapon == Weapon.goldenSpatula;
    if (!mustard && !spatula) return;
    final r = size.x * (mustard ? Tuning.mustardRadius : Tuning.spatulaRadius);
    var touched = 0;
    final bowled = <Target>[];
    for (final t in targets) {
      if (t == dead || t.dead || !t.kind.isBurger) continue;
      if (t.kind == TargetKind.boss) continue;
      final d = (Offset(t.x, t.y) - Offset(dead.x, dead.y)).distanceSquared;
      if (d > r * r) continue;
      if (mustard) {
        touched++;
        t.mustard = Tuning.mustardTime;
        if (t.tintAmount < 0.3) {
          t.tint = _mustardTint;
          t.tintAmount = 0.3;
        }
      } else {
        bowled.add(t);
      }
    }
    if (spatula && bowled.isNotEmpty) {
      // Heavy knockback: the flattened patty is batted into the burgers
      // nearest it, closest-to-Patty first, and knocks them down too.
      final from = Offset(dead.x, dead.y);
      bowled.sort(
        (a, b) => (Offset(a.x, a.y) - from).distanceSquared.compareTo(
          (Offset(b.x, b.y) - from).distanceSquared,
        ),
      );
      _clanging = true;
      for (final t in bowled.take(Tuning.spatulaBowl)) {
        tracers.add(
          _obtainTracer(from, Offset(t.x, t.y), const Color(0xFFE6EBFF), 6),
        );
        t.hitReact(dead.x, strength: 1);
        _hit(t, Offset(t.x, t.y));
        touched++;
      }
      _clanging = false;
    }
    if (touched == 0 || realTime - _perkShownAt < 1.0) return;
    _perkShownAt = realTime;
    if (spatula) {
      popups.add(_obtainPopup('CLANG!', dead.x, dead.y - 40, size: 14));
    } else {
      popups.add(
        _obtainPopup(
          'SLOWED x$touched',
          dead.x,
          dead.y - 40,
          size: 13,
          color: const Color(0xFFFFE01A),
        ),
      );
    }
  }

  /// The Relish Scattergun: the kill flings relish into the one nearest
  /// burger close by and pops it too (never a boss, never a hazard, and
  /// never a chain: the popped one doesn't fling again).
  void _relishPop(Target dead) {
    final r = size.x * Tuning.relishRadius;
    final from = Offset(dead.x, dead.y);
    Target? best;
    var bestD = r * r;
    for (final t in targets) {
      if (t == dead || t.dead || !t.kind.isBurger) continue;
      if (t.kind == TargetKind.boss) continue;
      final d = (Offset(t.x, t.y) - from).distanceSquared;
      if (d <= bestD) {
        bestD = d;
        best = t;
      }
    }
    final t = best;
    if (t == null) return;
    tracers.add(
      _obtainTracer(from, Offset(t.x, t.y), const Color(0xFF8CD448), 5),
    );
    _clanging = true;
    _hit(t, Offset(t.x, t.y));
    _clanging = false;
    if (realTime - _perkShownAt < 1.0) return;
    _perkShownAt = realTime;
    popups.add(
      _obtainPopup(
        'RELISHED!',
        dead.x,
        dead.y - 40,
        size: 14,
        color: const Color(0xFF8CD448),
      ),
    );
  }

  /// A burger that only counted because of the weapon's aim forgiveness:
  /// tell the player, so the upgrade they bought is something they can see.
  void _noteAimSave(Target t, Offset p) {
    if (!t.kind.isBurger || weapon.burgerAimBonus <= 0) return;
    final c = Offset(t.x + t.swirlX + t.knock.value, t.y + t.swirlY - t.hopY);
    final base = t.radius + Tuning.touchSlop;
    if ((c - p).distanceSquared <= base * base) return;
    aimSaves++;
    if (realTime - _aimSaveShownAt < 1.5) return; // never spammy
    _aimSaveShownAt = realTime;
    popups.add(
      _obtainPopup(
        'CLOSE ENOUGH',
        p.dx,
        p.dy - 28,
        size: 13,
        color: weapon.flashColor,
      ),
    );
  }

  Target? _targetAt(Offset p) {
    Target? best;
    var bestPriority = 4;
    var bestScore = double.infinity;
    for (final t in targets) {
      if (t.dead || identical(t, _ufoVictim)) continue;
      // Match the visible center, including recoil and the taunt hop.
      final delta =
          Offset(t.x + t.swirlX + t.knock.value, t.y + t.swirlY - t.hopY) - p;
      final radius = t.radius;
      // Salads and the customer get no forgiveness margin: only a tap on
      // them counts, so a near-miss aimed at a burger never costs a hat.
      // The customer counts only on her torso: her throwing hand (where
      // items leave from) is outside it, so shooting what she throws the
      // moment it leaves her hand is safe.
      final r = switch (t.kind) {
        TargetKind.customer => radius * 0.6,
        TargetKind.salad => radius * 0.85,
        _ =>
          radius +
              Tuning.touchSlop +
              (t.kind.isBurger ? weapon.burgerAimBonus : 0),
      };
      final distanceSquared = delta.distanceSquared;
      if (distanceSquared > r * r) continue;
      final direct = distanceSquared <= radius * radius;
      // Explicit priority prevents a nearby salad or customer from stealing
      // a valid shot. Direct safe hits beat the forgiveness margin.
      final priority = switch (t.kind) {
        TargetKind.customer || TargetKind.iceCreamMachine => 3,
        TargetKind.salad => 2,
        _ => direct ? 0 : 1,
      };
      if (priority > bestPriority) continue;
      final score = distanceSquared / (r * r) - t.z * 0.001;
      if (priority < bestPriority || score < bestScore) {
        bestPriority = priority;
        bestScore = score;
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
        _ripFoil(t, p);
        // The Ketchup Cannon's heavy shot staggers it, too.
        if (weapon.heavy) t.mustard = Tuning.ketchupStagger;
      case TargetKind.classic when t.taunting:
        _pettyCrit(t, p);
      case TargetKind.classic when t.floatie:
        _popFloatie(t, p);
      case TargetKind.sliderBox:
        _popSliderBox(t, shot: true);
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
      case TargetKind.doubleBacon:
        _destroy(t, p, corpse: TargetSprites.of(t.kind).defeated);
      case TargetKind.ninetyNine:
        _destroy(
          t,
          p,
          bonusGold: Tuning.ninetyNineGold,
          label: '99¢ SPECIAL! +${Tuning.ninetyNineGold} GOLD',
        );
      case TargetKind.miniSlider:
        _destroy(t, p, corpse: TargetSprites.of(t.kind).defeated);
      case TargetKind.classic:
      case TargetKind.curlyFry:
      case TargetKind.tumbleweed:
      case TargetKind.ghostPepper:
        _destroy(t, p);
    }
  }

  int _lastTipWave = -1;

  void _missed(Offset p) {
    if (_inAction) sound.play(Sfx.miss, volume: 0.55, rate: rand(0.9, 1.15));
    if (_inAction && (streak >= 5 || _rng.nextDouble() < 0.35)) {
      alvieSay(AlvieMoment.miss);
    }
    if (streak >= 3) {
      popups.add(
        _obtainPopup(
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

  /// 4-6 toppings burst outward and arc off the bottom of the screen.
  void _toppingBurst(Offset p) {
    final n = 4 + _rng.nextInt(3);
    for (var i = 0; i < n; i++) {
      _spray(
        i.isEven ? 'flying_pickle' : 'flying_cheese',
        p,
        1,
        size.x * 0.06,
        260,
        560,
      );
    }
  }

  void _destroy(
    Target t,
    Offset p, {
    String? label,
    int pointsMult = 1,
    int bonusGold = 0,
    String? corpse,
  }) {
    final reward = t.kind.reward;
    final points = reward.$1 * multiplier * pointsMult;
    debugKillGold += _addScore(points, reward.$2 + bonusGold, Offset(t.x, t.y));
    _record(t.kind, points);
    if (t.kind.isBurger && t.kind != TargetKind.boss && _inAction) {
      _weaponSplash(t);
    }
    if (storyExpansion && _inAction) _storyKill(t);
    if (t.kind.isBurger) {
      data.bump(Stat.burgersBlasted);
      if (_inAction &&
          art.hasCustom('encounter_vending') &&
          ++_vendingKills % 20 == 0) {
        _vendingTokens++;
        popups.add(_obtainPopup('+1 VENDING TOKEN', t.x, t.y - 50, size: 14));
      }
      if (_inAction &&
          wavePart == WavePart.regular &&
          _rareKind == 0 &&
          _rareWait < 90 &&
          _rng.nextDouble() < 0.005) {
        _rareKind = 2;
        _rareAge = 0;
        data.save.discover('event.burger_funeral');
        _announce('BURGER FUNERAL', 'Please respect the family.');
      }
    }
    streak += 1;
    bestStreak = math.max(bestStreak, streak);
    if (const {5, 10, 20, 30}.contains(streak)) alvieSay(AlvieMoment.streak);
    if (_inAction &&
        streak >= 10 &&
        _lastTipWave != wave &&
        _rng.nextDouble() < 0.15) {
      _lastTipWave = wave;
      data.save.discover('event.alvie_tip');
      _addScore(0, 15, p);
      _announce(
        "ALVIE'S TIP JAR",
        '${baseGold(15)} base gold. Do not get used to it.',
      );
    }
    _checkDaily();
    if (t.kind == TargetKind.tumbleweed) {
      // Shatters into dozens of tumbling twigs, scattered the way the shot was going.
      final dir = Offset(t.x, t.y) - muzzle;
      final a = math.atan2(-dir.dy, dir.dx);
      for (var i = 0; i < 30 && debris.length < _debrisBudget; i++) {
        debris.add(
          _obtainDebris(
            art['fx_twig'],
            t.x,
            t.y,
            size.x * rand(0.04, 0.08),
            speedMin: 180,
            speedMax: 620,
            angleMin: a - 0.7,
            angleMax: a + 0.7,
          ),
        );
      }
    }
    // Reward a genuinely last-second save with a quiet, local cue.
    // No bonus score, extra damage, global flash or interruption.
    final closeCall = t.motion == Motion.road
        ? t.progress >= 0.9
        : t.motion == Motion.lob &&
              t.vy > 0 &&
              groundY - t.y <= t.vy * 0.18 &&
              t.y < groundY;
    if (_inAction &&
        t.kind.isBurger &&
        closeCall &&
        realTime - _lastCloseCall >= 2.5) {
      _lastCloseCall = realTime;
      popups.add(
        _obtainPopup(
          'CLOSE CALL!',
          t.x,
          t.y - 38,
          color: const Color(0xFFFFCC4D),
          size: 15,
        ),
      );
    }
    _explode(t.kind, Offset(t.x, t.y));
    _weaponSplat(p, 1);
    // Each target breaks in its own way.
    switch (t.kind) {
      case TargetKind.curlyFry:
        sound.play(Sfx.crunch, rate: rand(0.9, 1.1), pan: _pan(t.x));
      case TargetKind.tumbleweed:
        sound.play(Sfx.twigSnap, rate: rand(0.9, 1.1), pan: _pan(t.x));
      case TargetKind.ghostPepper:
        sound.play(Sfx.sizzle, pan: _pan(t.x));
      default:
        sound.play(
          Sfx.burgerSplat,
          volume: 0.9,
          rate: rand(0.92, 1.08),
          pan: _pan(t.x),
        );
    }
    haptics.splat();
    if (label != null) {
      popups.add(
        _obtainPopup(
          label,
          t.x,
          t.y - 34,
          color: const Color(0xFFFFCC4D),
          size: 15,
        ),
      );
    }
    if (weapon == Weapon.goldenSpatula) {
      // Cast-iron CLANG: the burger is sent flying backward in a burst of
      // toppings. The big pale word doesn't stack faster than flashes may.
      if (realTime - _lastClangAt >= Tuning.minScreenFlashGap) {
        _lastClangAt = realTime;
        popups.add(
          _obtainPopup(
            'CLANG!',
            p.dx,
            p.dy - 40,
            color: const Color(0xFFE0E6F5),
            size: 36,
          ),
        );
      }
      _toppingBurst(p);
      _shakeLight(9);
      t.flingDir = p.dx < size.x / 2 ? -1 : 1;
      t.kill(DeathStyle.fling);
    } else if (corpse != null && !isFever) {
      // X eyes, tongue out: the defeated sprite slumps and fades.
      t.asset = corpse;
      t.rotation = 0;
      t.kill(DeathStyle.slump);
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
    // Alvie says the mistake. One line beats a banner, a card and a receipt.
    if (data.stat(Stat.saladsShot) == 0) {
      _alvieLine('Really? A salad?');
    } else {
      alvieSay(AlvieMoment.saladShot, force: true);
    }
    if (state == GameState.tutorial) {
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
        if (state == GameState.tutorial &&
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
    voice.shout(Sfx.pattySalad.file);
    haptics.warning();
    _shakeHeavy();
    _redFlash(1);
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
    if (saladsShot >= Tuning.healthyEndingSalads) {
      _beginOutro(Ending.healthy);
    } else if (saladsShot == Tuning.healthyEndingSalads - 1) {
      // The road to Healthy Choices is signposted.
      banter.say(
        BanterLine(
          Speaker.alvie,
          'Two salads. One more and they make you a vegetarian.',
          patience: 5,
        ),
      );
    }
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
    if (weapon == Weapon.ketchupCannon) {
      // Pressurized: the longer you wait between shots, the bigger the blast.
      scale *= 0.8 + 0.5 * (_shotGap / 0.6).clamp(0.0, 1.0);
    }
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

  /// The gold a [base] amount pays before run multipliers, for UI text.
  static int baseGold(int base) => (base * Tuning.goldRate).round();

  /// Tests only: gold this run that came from shooting burgers and bosses.
  @visibleForTesting
  double debugKillGold = 0;

  double _addScore(int points, int gold, Offset at) {
    score += points;
    final goldMultiplier = math.min(
      Tuning.maxGoldMultiplier,
      (supersized ? Tuning.supersizeGold : 1) *
          (nightShift ? 2 : 1) *
          (lowBatteryOutlaw ? Tuning.lowBatteryGold : 1) *
          ShiftModifier.goldFor(runModifiers),
    );
    final added = gold * goldMultiplier * Tuning.goldRate;
    _goldAccum += added;
    // The epsilon stops float drift (0.2 x 10 = 1.9999...) costing a coin.
    goldEarned = (_goldAccum + 1e-6).floor();
    final m = multiplier;
    popups.add(
      _obtainPopup(
        m > 1 ? '+$points x$m' : '+$points',
        at.dx,
        at.dy,
        color: isFever
            ? _neon()
            : (isHighNoon ? const Color(0xFFFFCC4D) : const Color(0xFFFFFFFF)),
        size: isFever ? 32 : 26,
      ),
    );
    return added;
  }

  void _record(TargetKind kind, int points) {
    kills[kind] = (kills[kind] ?? 0) + 1;
    earnedBy[kind] = (earnedBy[kind] ?? 0) + points;
  }

  // ------------------------------------------------------------------
  // Lives & game over
  // ------------------------------------------------------------------

  void _loseLife(DeathCause cause, {bool quiet = false}) {
    if (lives <= 0 || gameOverCountdown != null || inOutro) return;
    if (_botHarness) {
      debugLifeLog.add({
        'wave': wave,
        'part': wavePart.name,
        'cause': cause.name,
        // How long the thing that hit her had been on screen.
        'age': _lastHitAge,
        'frozen': frozen > 0,
        'clogged': clogged,
        'ranch': ranchGlobs.any((g) => g.opacity > 0.3),
        'machine': machineActive,
        'fever': isFever,
        'supersized': supersized,
        'onScreen': targets.where((t) => !t.dead && t.kind.isBurger).length,
        'aim': _botAim?.kind.name ?? 'none',
        'aimDead': _botAim?.dead ?? false,
      });
      _lastHitAge = -1;
    }
    _alvieStartled(0.7);
    if (_demoSoak) {
      _boardRattle = 1; // QA soak: show the hit, never die
      return;
    }
    lives -= 1;
    if (!quiet) sound.play(Sfx.hatLost);
    alvieSay(AlvieMoment.hatLost);
    lostALife = true;
    lastDeathCause = cause;
    if (lives <= 0) {
      // Remember the circumstances: the receipt is written from them.
      _diedBlind = ranchGlobs.any((g) => !g.wiped && g.opacity > 0.3);
      _diedGreedy = supersized;
    }
    streak = 0;
    _boardRattle = 1;
    // A beat to recover after a hit (not during a boss's own attack).
    if (!_isBossOnScreen && lives > 0) {
      spawnTimer = math.max(spawnTimer, Tuning.hitBreather);
    }
    // The hat flies off Patty's head to its HUD slot, gets bitten, and crumbles.
    hatFlights.add(
      HatFlight(
        Offset(size.x / 2, _pattyFeet - _pattyHeight + 10),
        _hatSlot(lives),
      ),
    );
    if (!quiet) {
      _redFlash(0.7);
      haptics.warning();
    }
    if (lives == 1 && maxLives > 1) {
      alvieSay(AlvieMoment.nearDeath, force: true);
      // Once a run, maybe, Alvie digs a spare hat out from under the fryer.
      if (!_spareHatUsed &&
          !_mod(ShiftModifier.noRefunds) &&
          state != GameState.tutorial &&
          _rng.nextDouble() < Tuning.alvieSpareHatChance) {
        _spareHatUsed = true;
        _spareHatIn = 3;
      }
    }
    if (lives <= 0) _triggerGameOver();
  }

  /// Alvie's emergency power-up: one hat back (never with No Refunds).
  void _giveSpareHat() {
    if (!_inAction || gameOverCountdown != null || lives >= maxLives) return;
    if (_mod(ShiftModifier.noRefunds)) return;
    lives += 1;
    alvieSay(AlvieMoment.emergencyPowerUp, force: true);
    final r = _alvieRect;
    popups.add(
      _obtainPopup(
        '+1 HAT',
        r.center.dx + 30,
        r.top - 30,
        color: const Color(0xFFFFCC4D),
        size: 22,
      ),
    );
    sound.play(Sfx.tipJar);
    haptics.success();
  }

  /// Alvie says this exact line now (the moments that must land).
  void _alvieLine(String line) {
    _takeTheFloor();
    alvieSays.value = line;
    _alvieLineT = Tuning.lineSeconds(line);
    _alvieBubbleAge = 0;
    _alvieBubble = TextPainter(
      text: TextSpan(
        text: line,
        style: const TextStyle(
          fontFamily: 'SpecialElite',
          fontSize: Tuning.bubbleFontSize,
          color: Color(0xFF2B1A0E),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: Tuning.bubbleMaxWidth);
  }

  /// Alvie says something, if he isn't on cooldown and has a fresh line.
  void alvieSay(AlvieMoment moment, {bool force = false}) {
    if (!force &&
        (_intercomTimer > 0 ||
            _alvieLineT > 0 ||
            banter.busy ||
            voice.speaking ||
            linda.line != null ||
            _announceBusy > 0 ||
            _quiet ||
            // The story has the floor (a hat lost still gets its line).
            (_wander?.phase == WanderPhase.lookAround) ||
            (StoryDirector.protects(_storyStage) &&
                moment != AlvieMoment.hatLost &&
                moment != AlvieMoment.nearDeath) ||
            // Commentary waits for a quieter moment (a hat lost or the
            // last hat still gets its line).
            (_busyScreen &&
                moment != AlvieMoment.nearDeath &&
                moment != AlvieMoment.hatLost))) {
      return;
    }
    // A must-say line never talks over the conversation: it waits its turn.
    if (force && (banter.busy || _pattyLineT > 0 || linda.line != null)) {
      final line = alvie.say(
        moment,
        realTime,
        manager: wave >= 8 && _inRun,
        force: true,
      );
      if (line != null) {
        banter.say(BanterLine(Speaker.alvie, line, patience: 3));
      }
      return;
    }
    final line = alvie.say(
      moment,
      realTime,
      manager: wave >= 8 && _inRun,
      force: force,
    );
    if (line == null) return;
    _alvieReact(moment);
    alvieSays.value = line; // voiced in _updateVoices
    _alvieLineT = Tuning.lineSeconds(line);
    _alvieBubbleAge = 0;
    _alvieBubble = TextPainter(
      text: TextSpan(
        text: line,
        style: const TextStyle(
          fontFamily: 'SpecialElite',
          fontSize: Tuning.bubbleFontSize,
          color: Color(0xFF2B1A0E),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: Tuning.bubbleMaxWidth);
  }

  /// His face as he says it: the flat, half-lidded look for your mistakes;
  /// a cat's slow blink (a compliment) for a pet or a good streak.
  void _alvieReact(AlvieMoment moment) {
    switch (moment) {
      case AlvieMoment.miss:
      case AlvieMoment.saladShot:
      case AlvieMoment.hatLost:
      case AlvieMoment.customerShot:
      case AlvieMoment.propBroken:
      case AlvieMoment.nearDeath:
      case AlvieMoment.sighting:
        _alvieUnimpressed = Tuning.alvieUnimpressedSeconds;
      case AlvieMoment.petted:
      case AlvieMoment.streak:
        _alvieUnimpressed = 0;
        _alvieSlowBlink = Tuning.alvieSlowBlinkSeconds;
      default:
    }
  }

  /// Seconds left of Alvie's unimpressed look / of his slow blink.
  double _alvieUnimpressed = 0, _alvieSlowBlink = 0;

  /// Which Alvie to draw: eyes shut while he dozes, a slow blink, his
  /// everyday blink, the unimpressed look, or just Alvie.
  String _alvieFace({required bool asleep}) {
    String? face;
    if (asleep) {
      face = 'sidekick_alvie_blink';
    } else if (_alvieSlowBlink > 0) {
      final k = 1 - _alvieSlowBlink / Tuning.alvieSlowBlinkSeconds;
      face = k < 0.3 || k > 0.8
          ? 'sidekick_alvie_unimpressed'
          : 'sidekick_alvie_blink';
    } else if (_alvieBlink.closed) {
      face = 'sidekick_alvie_blink';
    } else if (_alvieUnimpressed > 0) {
      face = 'sidekick_alvie_unimpressed';
    }
    return face != null && art.hasCustom(face) ? face : 'sidekick_alvie';
  }

  /// Alvie says one exact line (for scripted moments).
  void alvieSayLine(String line) {
    _takeTheFloor();
    alvieSays.value = line;
    _alvieLineT = Tuning.lineSeconds(line);
    _alvieBubbleAge = 0;
    _alvieBubble = TextPainter(
      text: TextSpan(
        text: line,
        style: const TextStyle(
          fontFamily: 'SpecialElite',
          fontSize: Tuning.bubbleFontSize,
          color: Color(0xFF2B1A0E),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: Tuning.bubbleMaxWidth);
  }

  // ------------------------------------------------------------------
  // The story between the waves: Linda, the aliens, and who says what
  // ------------------------------------------------------------------

  /// Moving on to a new place, with the aliens loose: a postcard of what
  /// they're up to there, in the quiet between waves (the next wave waits).
  void _maybePostcard() {
    if (!aliensKnown || _firstShift || _botHarness || wave >= finalWave) {
      return;
    }
    final next = Location.forWave(wave + 1);
    if (next == propField.location) return;
    final card = switch (next) {
      Location.gasStation => 'story_gas_station',
      Location.countyFair =>
        _rng.nextBool() ? 'story_fair_judging' : 'story_fair_ride',
      _ => null, // the extended story tells its own (chapter scenes)
    };
    if (card == null || !art.hasCustom(card)) return;
    postcard = card;
    _postcardT = 0;
    _postcardLen = Tuning.postcardTime;
    _postcardCaption = 'Meanwhile...';
    _partTimer += Tuning.postcardTime;
  }

  // ---- The extended story: chapter postcards and story beats ----

  /// Each new place's opening postcard and what it says.
  static const _chapterCards = {
    Location.motel: (
      'story_motel_pool',
      'Linda checked in. So did the aliens. Nobody asked for a receipt.',
    ),
    Location.grocery: (
      'story_grocery',
      'Meanwhile, at the grocery store, Alvie promoted himself.',
    ),
    Location.area57: (
      'story_area57',
      'Area 57. Linda walked through security and came back with a badge.',
    ),
    Location.factory: (
      'story_factory',
      'The Burger Factory. Linda is reading the paperwork. All of it.',
    ),
    Location.corporate: (
      'story_corporate',
      'Corporate Headquarters. The board will see you now.',
    ),
    Location.mothership: (
      'story_mothership',
      'Area 58. It was a spaceship the whole time.',
    ),
  };

  /// Seconds until this chapter's postcard goes up (after the banners).
  double? _cardIn;

  /// The wave whose story beat has already played (one per wave at most).
  int _beatWave = 0;

  void _queueChapterCard(int n) {
    _cardIn = null;
    if (!storyExpansion || _botHarness) return;
    final c = Chapter.forWave(n);
    if (n != c.startWave) return;
    final entry = _chapterCards[c.location];
    if (entry == null || !art.hasCustom(entry.$1)) return;
    _cardIn = 2.4; // the place's name and the wave banner come first
    // The line waits for the card: a calm start at every new place.
    spawnTimer = math.max(spawnTimer, 2.4 + Tuning.storyCardTime + 0.4);
  }

  void _updateChapterCard(double dt) {
    final due = _cardIn;
    if (due == null || !_inAction) return;
    _cardIn = due - dt;
    if (_cardIn! > 0) return;
    _cardIn = null;
    final entry = _chapterCards[propField.location];
    if (entry == null || !storyExpansion) return;
    // The aliens are in every picture from here on.
    if (!aliensKnown) _aliensLanded();
    postcard = entry.$1;
    _postcardT = 0;
    _postcardLen = Tuning.storyCardTime;
    _postcardCaption = entry.$2;
  }

  /// The conversation each extended-story wave has, once, in a quiet
  /// moment: short exchanges, never two at once, captioned like every line.
  List<BanterLine>? _storyBeat(int n) {
    BanterLine l(Speaker who, String text) =>
        BanterLine(who, text, patience: 12, hold: 1.8);
    return switch (n) {
      // Chapter 5: The Questionable Vacation (the Motel).
      11 => [
        l(Speaker.patty, 'Linda? Is that a pool party?'),
        l(Speaker.linda, 'I HAVE A RESERVATION.'),
        l(Speaker.alvie, "I've seen better accommodations behind a dumpster."),
      ],
      12 => [
        l(Speaker.patty, "Linda, how'd you get out of that UFO?"),
        l(Speaker.linda, 'THEY DROPPED ME OFF.'),
        l(Speaker.alvie, 'Like a taxi. With tentacles.'),
      ],
      13 => [
        l(Speaker.patty, 'Is the little one stuck in the pool floatie?'),
        l(Speaker.alvie, "Leave him. He's thriving."),
      ],
      // Chapter 6: Cleanup on Aisle Five (the Grocery Store).
      14 => [
        l(Speaker.patty, 'Linda. There is a burger outbreak.'),
        l(Speaker.linda, 'I NEEDED EGGS.'),
        l(Speaker.alvie, 'Attention shoppers. Management has given up.'),
      ],
      15 => [
        l(Speaker.alvie, "I'm the store manager now. Nobody stopped me."),
        l(Speaker.patty, 'Nobody could FIND you.'),
      ],
      16 => [
        l(Speaker.patty, 'One of them is riding the checkout belt.'),
        l(Speaker.alvie, 'And the little one is in the claw machine. Again.'),
        l(Speaker.linda, "HE'S ON BREAK."),
      ],
      // Chapter 7: Absolutely Nothing Suspicious (Area 57).
      17 => [
        l(Speaker.patty, 'The aliens were investigating the burgers too?'),
        l(Speaker.linda, "I'LL BE RIGHT BACK."),
        l(Speaker.alvie, 'Of course Linda has government clearance.'),
      ],
      18 => [
        l(Speaker.patty, 'Is that an employee badge?'),
        l(Speaker.linda, 'NO FURTHER QUESTIONS.'),
        l(Speaker.patty, 'Nobody is going to explain that?'),
      ],
      19 => [
        l(
          Speaker.alvie,
          'The small one tried the scanner. It scanned him back.',
        ),
        l(Speaker.patty, 'Is he okay?'),
        l(Speaker.alvie, 'He is classified now.'),
      ],
      // Chapter 8: The Secret Sauce (the Burger Factory).
      20 => [
        l(Speaker.patty, 'So THIS is where the burgers come from.'),
        l(Speaker.alvie, 'This explains the employee turnover.'),
      ],
      21 => [
        l(Speaker.linda, 'THE PAPERWORK SAYS PICKLES.'),
        l(Speaker.patty, 'The pickles?! It was always the pickles!'),
      ],
      22 => [
        l(Speaker.alvie, "My raise was denied again. Signed: 'L.'"),
        l(Speaker.patty, 'Lots of people start with L.'),
        l(Speaker.alvie, 'Name one.'),
      ],
      // Chapter 9: Corporate Wants a Word (Corporate Headquarters).
      23 => [
        // Points at Linda without saying it: her reveal is Wave 25's.
        l(
          Speaker.alvie,
          'Her badge says Accounting. Her parking spot says CEO.',
        ),
        l(Speaker.patty, "Maybe she's just really good at accounting?"),
        l(Speaker.alvie, 'Nobody is that good at accounting.'),
      ],
      24 => [
        l(Speaker.linda, 'I BROUGHT THE EVIDENCE.'),
        l(Speaker.patty, 'Linda, that is a receipt.'),
        l(Speaker.linda, 'THEY FORGOT THE RANCH.'),
      ],
      25 => [
        l(
          Speaker.alvie,
          'The aliens are in the board meeting. They are winning.',
        ),
        l(Speaker.patty, 'Corporate. You wanted a word?'),
      ],
      // Chapter 10: the Mothership (secret; after the twist).
      26 => [
        l(Speaker.patty, 'Is the building... flying?'),
        l(Speaker.alvie, 'I want hazard pay. Backdated.'),
      ],
      27 => [
        l(Speaker.patty, 'That tank is full of PICKLES.'),
        l(Speaker.linda, "DON'T TOUCH THE TANKS."),
        l(Speaker.alvie, "She said it calmly. That's worse."),
      ],
      28 => [
        l(Speaker.alvie, "Gravity's off. Aim where they're going."),
        l(Speaker.patty, 'My hat is floating away!'),
      ],
      29 => [
        l(Speaker.patty, 'Every screen in here is watching a pickle.'),
        l(Speaker.linda, 'FOR YEARS.'),
        l(Speaker.alvie, 'Watching? Or farming?'),
      ],
      30 => [
        l(Speaker.linda, "WHATEVER YOU DO, DON'T BREAK THE BIG TANK."),
        l(Speaker.patty, "Define 'big.'"),
      ],
      _ => null,
    };
  }

  /// What's said over the twist cutscenes (captioned on the cards, voiced
  /// like every other line). [Ending.corporate]: the desk. Then
  /// [Ending.mothership]: the real story. 'credits': the drive-thru.
  static List<BanterLine> cutsceneLines(String scene) {
    BanterLine l(Speaker who, String text) => BanterLine(who, text);
    return switch (scene) {
      'corporate' => [
        l(Speaker.patty, 'Linda...?'),
        l(Speaker.linda, "YOU'RE ALL GETTING WRITTEN UP."),
        l(Speaker.alvie, 'I KNEW accounting was corrupt.'),
      ],
      'mothership' => [
        l(Speaker.linda, 'I WAS CONTAINING IT.'),
        l(Speaker.patty, 'Containing WHAT?'),
        l(Speaker.linda, 'THE PICKLES. YOU KEPT BREAKING MY TANKS.'),
        l(Speaker.patty, 'And the UFO?'),
        l(Speaker.linda, 'IT WAS MY RIDE.'),
        l(Speaker.alvie, "So we've been making it worse? Fantastic."),
      ],
      'credits' => [l(Speaker.patty, "You've got to be kidding me.")],
      _ => const [],
    };
  }

  /// Plays [line]'s recorded voice now (cutscenes: the card is the caption).
  /// Returns how long it runs, in seconds (0 if it has no recording).
  double speakCutsceneLine(BanterLine line) =>
      voice.sayNow(line.speaker, line.text);

  /// How much this wave's conversation matters: Corporate and the
  /// Mothership tell the big reveals, and get the floor for them.
  StoryWeight get _beatWeight =>
      propField.location == Location.corporate ||
          propField.location == Location.mothership
      ? StoryWeight.major
      : StoryWeight.essential;

  void _maybeStoryBeat() {
    if (!storyExpansion ||
        (_botHarness && !debugStoryInHarness) ||
        _beatWave == wave ||
        inOutro) {
      return;
    }
    if (postcard != null || _cardIn != null || !banter.idle) return;
    if (gameOverCountdown != null || !_inAction) return;
    final lines = _storyBeat(wave);
    if (lines == null) {
      _beatWave = wave;
      return;
    }
    if (isFever) return;
    // A wave that never settled (ranch on the lens, a busy boss wave) still
    // gets its conversation: in the quiet before the boss, or in the break
    // after the wave. The story is never skipped.
    final fallback =
        wavePart == WavePart.bossWarning || wavePart == WavePart.cleared;
    if (!fallback) {
      // A boss wave talks before the boss; the others once things settle.
      final at = _bossWave ? 3.0 : (_chapterStep == 0 ? 6.0 : 7.0);
      if (wavePart != WavePart.regular || waveClock < at) return;
      // The Story Director waits for a lull (the big reveals wait for the
      // road to clear); never forever.
      _beatWaited += _lastDt;
      if (!StoryDirector.mayBegin(
        _storyMoment,
        _beatWeight,
        waited: _beatWaited,
      )) {
        return;
      }
    }
    _beatWave = wave;
    _beatWaited = 0;
    _beatPlaying = _beatWeight;
    _logStory('beat', fallback: fallback);
    if (lines.any((x) => x.speaker == Speaker.linda)) linda.storyVisit(size.x);
    banter.exchange(lines);
  }

  /// Tap anywhere to put the postcard down early.
  bool _dismissPostcard() {
    if (postcard == null) return false;
    if (_postcardT >= 0.4) {
      final left = _postcardLen - 0.3 - _postcardT;
      if (left > 0) {
        _postcardT += left;
        _partTimer = math.max(0.4, _partTimer - left);
        // A chapter card holds the line back: let it come.
        if (wavePart == WavePart.regular) {
          spawnTimer = math.min(spawnTimer, 0.9);
        }
      }
    }
    return true;
  }

  void _drawPostcard(Canvas canvas) {
    final card = postcard;
    if (card == null) return;
    final t = _postcardT, end = _postcardLen;
    final a = math.min(t / 0.3, (end - t) / 0.3).clamp(0.0, 1.0);
    canvas.drawRect(
      Offset.zero & Size(size.x, size.y),
      Paint()..color = Color.fromRGBO(10, 6, 3, 0.55 * a),
    );
    final img = art[card];
    final w = math.min(size.x * 0.72, 340.0);
    final h = w * img.height / img.width;
    // The caption wraps under the picture (chapter cards say what happened).
    final tp = TextPainter(
      text: TextSpan(
        text: _postcardCaption,
        style: TextStyle(
          fontFamily: 'SpecialElite',
          fontSize: 16,
          height: 1.15,
          color: Color.fromRGBO(43, 26, 14, a),
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: w - 8);
    final capH = math.max(30.0, tp.height + 14);
    canvas.save();
    canvas.translate(size.x / 2, size.y * 0.47 + (1 - a) * 30);
    canvas.rotate(-0.035);
    final frame = Rect.fromCenter(
      center: Offset.zero,
      width: w + 16,
      height: h + 16 + capH,
    );
    canvas.drawRect(
      frame.shift(const Offset(4, 6)),
      Paint()..color = Color.fromRGBO(0, 0, 0, 0.35 * a),
    );
    canvas.drawRect(frame, Paint()..color = Color.fromRGBO(250, 243, 226, a));
    _drawImage(
      canvas,
      img,
      Rect.fromLTWH(-w / 2, frame.top + 8, w, h),
      opacity: a,
    );
    tp.paint(
      canvas,
      Offset(-tp.width / 2, frame.top + 8 + h + (capH - tp.height) / 2),
    );
    canvas.restore();
  }

  void _updateStory(double dt) {
    if (state == GameState.paused) return;
    _shotHeat *= math.exp(-dt / 1.2);
    if (StoryDirector.protects(_storyStage)) {
      _storyGraceUntil = realTime + Tuning.storyGrace;
    }
    if (_beatPlaying != null && banter.idle && !voice.speaking) {
      _beatPlaying = null;
    }
    _updateWander(dt);
    _updateChapterCard(dt);
    _maybeStoryBeat();
    if (postcard != null) {
      _postcardT += dt;
      if (_postcardT >= _postcardLen) postcard = null;
    }
    _updateStoryUfo(dt);
    _updateOutro(dt);
    final s = alienScene;
    if (s != null) {
      if (_inAction) {
        for (final cue in s.update(dt)) {
          _sceneCue(s, cue);
        }
      }
      if (linda.visible && !s.lindaLeaves) {
        // She holds her mark (and her tongue) while the scene plays.
        linda
          ..x = s.lindaX
          ..dir = 1
          ..speed = 0
          ..mode = LindaMode.look
          ..modeT = 99
          ..mutterIn = 99;
      } else if (linda.visible &&
          s.lindaLeaves &&
          linda.mode != LindaMode.walk) {
        linda
          ..dir = -1
          ..mode = LindaMode.walk
          ..mutterIn = 8;
      }
      if (s.done) alienScene = null;
    } else {
      _maybeStartScene();
    }
    _updateBanter(dt);
  }

  /// The first abduction: a few seconds after Linda wanders on at the
  /// Drive-Thru, in a quiet moment, the UFO comes for her.
  void _updateStoryUfo(double dt) {
    final due = _storyUfoIn;
    if (due == null) return;
    if (!linda.visible || !_lindaUfoWave || _lindaUfoThisRun) {
      _storyUfoIn = null;
      return;
    }
    final calm =
        _inAction &&
        wavePart == WavePart.regular &&
        _rareKind == 0 &&
        !_vendingShowing &&
        !_hazardActive &&
        !_specialOnScreen &&
        !isFever &&
        // Somewhere the saucer can reach her, not on her way out.
        linda.x > size.x * 0.12 &&
        linda.x < size.x * 0.88;
    if (!calm) return;
    // A quiet road (spawning is already eased): wait for the last few
    // burgers to clear, but never so long that the story is missed.
    final busy = targets.where((t) => !t.dead && t.kind.isBurger).length;
    _storyUfoWaited += dt;
    if (busy > Tuning.storyUfoQuietBurgers &&
        _storyUfoWaited < Tuning.storyUfoQuietWait) {
      return;
    }
    _storyUfoIn = due - dt;
    if (_storyUfoIn! > 0) return;
    _storyUfoIn = null;
    _storyUfoWaited = 0;
    linda.isCameo = false; // the story beats the walk-by
    if (_startUfo(lindaOnly: true)) _rareKind = 1;
  }

  /// The alien scene this location stages (once a run), if any.
  AlienSceneKind? get _sceneHere => switch (propField.location) {
    Location.gasStation => AlienSceneKind.gasPump,
    Location.countyFair =>
      afterHours ? AlienSceneKind.glowParty : AlienSceneKind.judging,
    _ => null, // the extended story stages its own chapter scenes
  };

  /// This wave still owes the story its scene: nothing else special
  /// starts until it has played (the Wave 9 glow sticks were sometimes
  /// crowded out by a vending machine or a rare sight).
  bool get _scenePending {
    if (!aliensKnown ||
        wave > finalWave ||
        wavePart != WavePart.regular ||
        waveClock > Tuning.sceneLatestStart) {
      return false;
    }
    final kind = _sceneHere;
    return kind != null && !_scenesThisRun.contains(kind);
  }

  void _maybeStartScene() {
    if (!aliensKnown ||
        state != GameState.playing ||
        wavePart != WavePart.regular ||
        gameOverCountdown != null ||
        inOutro ||
        wave > finalWave) {
      return;
    }
    final kind = _sceneHere;
    if (kind == null || _scenesThisRun.contains(kind)) return;
    // Early in a wave (after the banner). On a boss wave the boss waits
    // for the scene to finish (see _updateWave); on a regular wave it may
    // run on into the quiet after the wave, so a late start still gets
    // its moment.
    if (waveClock < 2.5 || waveClock > Tuning.sceneLatestStart) return;
    if (_encounterBusy() || _hazardActive || isFever) return;
    // The Story Director picks the moment: a lull (few burgers, little
    // shooting, nobody talking, nothing announced). The longer it has
    // waited the less choosy it is, so the scene is never skipped.
    _sceneWaited += _lastDt;
    if (!StoryDirector.mayBegin(
      _storyMoment,
      StoryWeight.essential,
      waited: _sceneWaited,
    )) {
      return;
    }
    _sceneWaited = 0;
    _logStory('scene:${kind.name}');
    startAlienScene(kind);
  }

  /// Starts [kind] now (the game picks the moment; tests and the playtest
  /// page call this directly).
  void startAlienScene(AlienSceneKind kind) {
    final s = switch (kind) {
      AlienSceneKind.gasPump => AlienScene.gasPump(
        screenW: size.x,
        groundY: _lindaGroundY,
        height: _alienHeight,
        rng: _rng,
      ),
      AlienSceneKind.judging => AlienScene.judging(
        screenW: size.x,
        groundY: _lindaGroundY,
        height: _alienHeight,
        rng: _rng,
      ),
      AlienSceneKind.glowParty => AlienScene.glowParty(
        screenW: size.x,
        groundY: _lindaGroundY,
        height: _alienHeight,
        rng: _rng,
      ),
      AlienSceneKind.curtainCall => AlienScene.curtainCall(
        screenW: size.x,
        groundY: _lindaGroundY,
        height: _alienHeight,
        rng: _rng,
      ),
    };
    alienScene = s;
    _scenesThisRun.add(kind);
    // Linda walks on (or is already here) and takes her mark.
    linda.leave();
    linda.wait = 0;
    linda.update(0.01, allowed: true, screenWidth: size.x);
    linda
      ..isCameo = false
      ..x = s.lindaX
      ..dir = 1
      ..mode = LindaMode.look
      ..modeT = 99
      ..speed = 0
      ..mutterIn = 99;
    // Whatever she arrived saying waits its turn like everyone else.
    final arrival = linda.line ?? linda.takeArrival();
    linda
      ..line = null
      ..lineT = 0;
    if (arrival != null) {
      banter.say(BanterLine(Speaker.linda, arrival, patience: 4));
    }
    if (kind == AlienSceneKind.curtainCall) return;
    // The opening can wait out a short scramble: the scene is long.
    banter.exchange([for (final l in _sceneOpening(kind)) l..patience = 10]);
  }

  List<BanterLine> _sceneOpening(AlienSceneKind kind) {
    final callback = _lindaTakenThisRun;
    return switch (kind) {
      AlienSceneKind.gasPump =>
        callback
            ? [
                BanterLine(Speaker.patty, 'Are those the guys from the UFO?'),
                BanterLine(Speaker.alvie, 'They look stranded.'),
              ]
            : [
                BanterLine(Speaker.alvie, 'Oh good. The aliens are back.'),
                BanterLine(Speaker.patty, 'Did they follow us here?'),
              ],
      AlienSceneKind.judging => [
        if (linda.antenna)
          BanterLine(Speaker.linda, 'THE ANTENNA IS NOT A COSTUME.')
        else
          BanterLine(Speaker.patty, 'Is Linda... in a livestock show?'),
        BanterLine(Speaker.alvie, 'She did not sign up for this.'),
      ],
      AlienSceneKind.glowParty =>
        callback
            ? [
                BanterLine(
                  Speaker.alvie,
                  'Same three. They brought glow '
                  'sticks.',
                ),
                BanterLine(Speaker.patty, 'They came prepared!'),
              ]
            : [
                BanterLine(
                  Speaker.patty,
                  'The fair is closed. Why are they '
                  'here?',
                ),
                BanterLine(Speaker.alvie, 'Why are any of us here?'),
              ],
      AlienSceneKind.curtainCall => const [],
    };
  }

  void _sceneCue(AlienScene s, String cue) {
    switch (cue) {
      case AlienScene.cueConfer:
        voice.alien();
      case AlienScene.cueHop:
        sound.play(Sfx.alienPop, volume: 0.3, rate: 1.35);
      case AlienScene.cueClank:
        sound.play(Sfx.metalHit, volume: 0.22);
      case AlienScene.cueSpray:
        sound.play(Sfx.sizzle, volume: 0.3);
        sound.play(Sfx.whoosh, volume: 0.25, rate: 0.8);
      case AlienScene.cueThud:
        sound.play(Sfx.thud, volume: 0.28);
      case AlienScene.cueEep:
        if (!voice.alien(squeak: true)) {
          sound.play(Sfx.alienEep, volume: 0.45);
        }
      case AlienScene.cueCard:
        sound.play(Sfx.uiTap, volume: 0.35, rate: 1.2);
      case AlienScene.cueStare:
        banter.say(
          BanterLine(Speaker.linda, '${s.lowScore}?', patience: 2.5, hold: 1.6),
        );
      case AlienScene.cueCrack:
        sound.play(Sfx.uiTap, volume: 0.4, rate: 0.7);
      case AlienScene.cueGive:
        sound.play(Sfx.alienPop, volume: 0.35);
        final had = linda.antenna;
        linda.antenna = true; // and now it glows
        banter.say(
          BanterLine(
            Speaker.linda,
            had ? 'GREAT. NOW IT LIGHTS UP.' : 'I AM NOT ONE OF YOU.',
            patience: 3,
            hold: 1.9,
          ),
        );
      case AlienScene.cueWrapUp:
        banter.exchange(_sceneWrapUp(s.kind));
    }
  }

  int _lastWrapUp = -1;

  /// How each scene ends: one of a few exchanges, never the same twice in
  /// a row. Now and then Patty says something ridiculous and Alvie answers
  /// the only way he can.
  List<BanterLine> _sceneWrapUp(AlienSceneKind kind) {
    const ignore = "I'm not even gonna acknowledge that.";
    final options = switch (kind) {
      AlienSceneKind.gasPump => [
        [
          BanterLine(Speaker.linda, 'THAT WAS DIESEL.'),
          BanterLine(Speaker.patty, 'Should we help them?'),
          BanterLine(Speaker.alvie, 'We should not.'),
        ],
        [
          BanterLine(Speaker.patty, 'They want gas for the saucer.'),
          BanterLine(Speaker.alvie, 'From a pump that closed in 1987.'),
          BanterLine(Speaker.linda, 'STILL FASTER THAN ACCOUNTING.'),
        ],
        [
          BanterLine(Speaker.patty, 'Maybe the pump takes coupons.'),
          BanterLine(Speaker.alvie, ignore),
        ],
      ],
      AlienSceneKind.judging => [
        [
          BanterLine(Speaker.patty, "Linda, you're a ten."),
          BanterLine(Speaker.alvie, ignore),
        ],
        [
          BanterLine(Speaker.linda, 'I DID NOT ENTER THIS.'),
          BanterLine(Speaker.alvie, "She's been robbed. Of nothing."),
        ],
        [
          BanterLine(Speaker.patty, 'Do aliens give out blue ribbons?'),
          BanterLine(Speaker.alvie, 'Only for abductions.'),
          BanterLine(Speaker.linda, 'NOT FUNNY.'),
        ],
      ],
      AlienSceneKind.glowParty => [
        [
          BanterLine(Speaker.patty, 'Should we get glow sticks?'),
          BanterLine(Speaker.alvie, 'We are holding guns, Patty.'),
        ],
        [
          BanterLine(
            Speaker.alvie,
            'Is this a rave? I am not dressed for a '
            'rave.',
          ),
        ],
        [
          BanterLine(Speaker.patty, 'Linda looks... festive.'),
          BanterLine(Speaker.linda, "DON'T."),
        ],
      ],
      AlienSceneKind.curtainCall => <List<BanterLine>>[],
    };
    if (options.isEmpty) return const [];
    var i = _rng.nextInt(options.length);
    if (i == _lastWrapUp) i = (i + 1) % options.length;
    _lastWrapUp = i;
    return options[i];
  }

  /// A short exchange as some waves start (after the intercom has had its
  /// say). Alvie starts the shift helpful and ends it frayed.
  void _queueWaveBanter(int n) {
    if (_firstShift || _botHarness || n > finalWave) return;
    BanterLine a(String t) =>
        BanterLine(Speaker.alvie, t, priority: BanterPriority.chatter);
    BanterLine p(String t) =>
        BanterLine(Speaker.patty, t, priority: BanterPriority.chatter);
    const ignore = "I'm not even gonna acknowledge that.";
    final options = switch (n) {
      2 => [
        [a("You're doing great. I'm being supportive.")],
        [p('Easy. Like a lunch rush.'), a('It is literally a lunch rush.')],
      ],
      3 => [
        [a('Big one coming. Aim for the face.'), p('They are all face.')],
      ],
      4 => [
        [p('Why are we at a gas station?'), a('The burgers took the highway.')],
        [a('Smells like 1987 out here.')],
      ],
      5 => [
        [
          a('She has soccer practice. Be nice.'),
          p('I am always nice.'),
          a('Sure.'),
        ],
      ],
      6 => [
        [
          a('Kitchen says the ice cream machine is fine.'),
          p('Is it fine?'),
          a('It has never been fine.'),
        ],
        [p('I could really go for a soft-serve.'), a(ignore)],
      ],
      7 => [
        [p('A fair! Corn dogs!'), a('Focus. Please.')],
        [a('For the record, I hate fairs.')],
      ],
      8 => [
        [a("I'm on your side now. Don't make it weird."), p('Too late.')],
      ],
      9 when afterHours => [
        [
          a('The fair closed an hour ago.'),
          p("The burgers didn't get the memo."),
        ],
        [p('Why is everything glowing?'), a('Do not eat anything that glows.')],
      ],
      9 => [
        [a('Her again. I am concerned.'), p("She's a regular.")],
        [p('Maybe she just needs a hug.'), a(ignore)],
      ],
      10 =>
        !lostALife && saladsShot == 0
            ? [
                [
                  BanterLine(Speaker.alvie, "Not one hat lost. Don't jinx it."),
                  BanterLine(Speaker.patty, 'Jinx what?'),
                ],
              ]
            : [
                [
                  BanterLine(Speaker.patty, 'Back where it all started.'),
                  BanterLine(Speaker.alvie, 'Full circle. Like a bun.'),
                ],
              ],
      _ => <List<BanterLine>>[],
    };
    if (options.isEmpty) return;
    // Not every wave: a little goes a long way (always before the finale).
    if (n != finalWave && !afterHours && _rng.nextDouble() > 0.6) return;
    banter.exchange(options[_rng.nextInt(options.length)]);
  }

  void _updateBanter(double dt) {
    if (_pattyLineT > 0) {
      _pattyLineT -= dt;
      if (_pattyLineT <= 0) pattySays = null;
    }
    final speaking = banter.current;
    // Linda doesn't mutter over somebody else's line.
    if (linda.line != null &&
        speaking?.speaker != Speaker.linda &&
        (_alvieLineT > 0 ||
            _pattyLineT > 0 ||
            (voice.speaking && !voice.isVoicing(Speaker.linda, linda.line)))) {
      linda
        ..line = null
        ..lineT = 0;
    }
    final blocked =
        _intercomTimer > 0 ||
        _announceBusy > 0 ||
        voice.speaking ||
        (speaking == null && (_alvieLineT > 0 || linda.line != null));
    final intensity = !_inRun && !inOutro
        ? 0
        : (_isBossOnScreen || _hazardActive || isFever || isHighNoon)
        ? 2
        : (lives <= 1 ||
              targets.where((t) => !t.dead).length >= Tuning.maxTargets - 3)
        ? 1
        : 0;
    final line = banter.update(dt, blocked: blocked, intensity: intensity);
    if (line == null) return;
    switch (line.speaker) {
      case Speaker.alvie:
        _alvieLine(line.text);
        _alvieLineT = line.duration;
      case Speaker.patty:
        _pattyLine(line.text, line.duration);
      case Speaker.linda:
        if (linda.visible) {
          linda
            ..line = line.text
            ..lineT = line.duration;
        }
    }
  }

  /// Alvie is about to speak: anyone else mid-line stops, so two bubbles
  /// never talk at once. (The conversation's own Alvie lines pass through.)
  void _takeTheFloor() {
    if (banter.current?.speaker == Speaker.alvie) return;
    if (banter.current != null) banter.current = null;
    _pattyLineT = 0;
    pattySays = null;
    if (linda.line != null) {
      linda
        ..line = null
        ..lineT = 0;
    }
  }

  /// Gives every bubble on screen its voice, and keeps the bubble up until
  /// the voice is done.
  void _updateVoices(double dt) {
    final started = voice.update(dt, {
      if (alvieSays.value != null && _alvieLineT > 0)
        Speaker.alvie: alvieSays.value!,
      if (pattySays != null && _pattyLineT > 0) Speaker.patty: pattySays!,
      if (linda.visible && linda.line != null) Speaker.linda: linda.line!,
    }, wave: wave);
    started.forEach((who, seconds) {
      final hold = seconds + 0.2;
      switch (who) {
        case Speaker.alvie:
          _alvieLineT = math.max(_alvieLineT, hold);
        case Speaker.patty:
          _pattyLineT = math.max(_pattyLineT, hold);
        case Speaker.linda:
          linda.lineT = math.max(linda.lineT, hold);
      }
    });
  }

  /// The background lives on: clouds, traffic, a lean toward your aim.
  void _updateAmbience(double dt) {
    ambience.enter(propField.location, afterHours: afterHours);
    ambience.quality = _effectsTier;
    // The scenery settles while the action is demanding (it keeps its
    // personality, just at half speed), and eases back in the lulls.
    _calmScene +=
        ((_busyScreen ? 1.0 : 0.0) - _calmScene) * math.min(1, dt * 1.5);
    ambience.update(
      dt,
      motion: MotionPrefs.scale * (1 - Tuning.busySceneMotion * _calmScene),
    );
    sound.setAmbience(
      afterHours
          ? 'amb_night'
          : switch (propField.location) {
              Location.fastFoodRestaurant => 'amb_desert',
              Location.gasStation => 'amb_gas',
              Location.countyFair => 'amb_fair',
              Location.motel => 'amb_motel',
              Location.mothership => 'amb_mothership',
              Location.grocery => 'amb_grocery',
              Location.area57 => 'amb_area57',
              Location.factory => 'amb_factory',
              Location.corporate => 'amb_corporate',
            },
    );
    lights.update(dt);
    final w = size.x;
    final aim = _inRun && realTime - lastShotTime < 3 && w > 0
        ? ((_lastShotX / w) * 2 - 1).clamp(-1.0, 1.0)
        : math.sin(realTime * 0.12) * 0.35;
    _parallax += (aim - _parallax) * math.min(1.0, dt * 1.6);
    final due = _sightIn;
    if (due == null || state != GameState.playing) return;
    _sightIn = due - dt;
    if (_sightIn! > 0) return;
    final calm =
        !_isBossOnScreen &&
        !_hazardActive &&
        !isFever &&
        alienScene == null &&
        _ufo == null &&
        wavePart == WavePart.regular;
    if (!calm) {
      _sightIn = 3; // wait for a quiet moment
      return;
    }
    _sightIn = null;
    final found = data.save.handbookDiscoveries;
    ambience.sendSight(
      seen: {
        for (final s in Sight.values)
          if (found.contains('sight.${s.name}')) s,
      },
    );
  }

  /// Somebody looked up at the right moment.
  void _sightSeen(Sight s) {
    if (data.save.discover('sight.${s.name}')) {
      final found = data.save.handbookDiscoveries
          .where((e) => e.startsWith('sight.'))
          .length;
      if (found >= Tuning.sightsForBadge) {
        _lindaFound(
          'event.background_check',
          'BACKGROUND CHECK',
          'You spotted $found rare sights. You notice things.',
        );
      }
    }
    alvieSay(AlvieMoment.sighting);
  }

  void _pattyLine(String text, double seconds) {
    pattySays = text;
    _pattyLineT = seconds;
    _pattyBubble = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontFamily: 'SpecialElite',
          fontSize: Tuning.bubbleFontSize,
          color: Color(0xFF2B1A0E),
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 170);
  }

  void _drawPattyBubble(Canvas canvas) {
    final tp = _pattyBubble;
    if (tp == null || _pattyLineT <= 0 || pattySays == null) return;
    final cx = size.x / 2 + pattyWidth * 0.18;
    final w = tp.width + 16, h = tp.height + 12;
    final left = (cx - w / 2).clamp(6.0, size.x - w - 6);
    // Above the sauce-pressure meter (which sits just over her hat).
    final box = Rect.fromLTWH(left, _pattyFeet - _pattyHeight - 36 - h, w, h);
    final a = (_pattyLineT / 0.25).clamp(0.0, 1.0) * _seeThrough(box);
    final paint = Paint()..color = Color.fromRGBO(255, 248, 232, 0.95 * a);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(10)),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(cx - 6, box.bottom)
        ..lineTo(cx + 6, box.bottom)
        ..lineTo(cx + pattyWidth * 0.12, box.bottom + 14)
        ..close(),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(10)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Color.fromRGBO(140, 30, 20, a),
    );
    canvas.saveLayer(
      box.inflate(2),
      Paint()..color = Color.fromRGBO(0, 0, 0, a),
    );
    tp.paint(canvas, box.topLeft + const Offset(8, 6));
    canvas.restore();
  }

  // --- Endings: a beat to land on before the screen -------------------

  /// The road clears, Linda and the aliens wander on to watch (once they're
  /// part of the story), the right people say the right thing, and only
  /// then does the ending screen come up.
  void _beginOutro(Ending which) {
    if (inOutro) return;
    if (_botHarness) {
      which == Ending.healthy ? startHealthyEnding() : _startVictory(which);
      return;
    }
    _outroEnding = which;
    _outroT = 0;
    gameOverCountdown = null;
    if (which == Ending.healthy) ending = Ending.healthy;
    for (final t in targets) {
      if (!t.dead) t.kill(DeathStyle.fade);
    }
    _breath(1.4, scale: which == Ending.healthy ? 0.35 : 0.6);
    banter.clear();
    alienScene = null;
    if (which != Ending.healthy && aliensKnown) {
      startAlienScene(AlienSceneKind.curtainCall);
      banter.clear(); // their arrival line can wait for the sequel
    }
    BanterLine l(Speaker s, String t) => BanterLine(
      s,
      t,
      priority: BanterPriority.warning,
      patience: 8,
      hold: 1.7,
    );
    banter.exchange(switch (which) {
      Ending.justice => [
        l(Speaker.patty, 'Order up. Justice, extra crispy.'),
        l(Speaker.alvie, 'Corporate is going to hear about this.'),
        if (aliensKnown) l(Speaker.linda, 'CAN WE GO HOME NOW.'),
      ],
      Ending.flawless => [
        l(Speaker.alvie, 'Not one hat. I will allow it.'),
        l(Speaker.patty, 'Was that a compliment?'),
        l(Speaker.alvie, 'No.'),
      ],
      Ending.alvie => [
        l(Speaker.alvie, 'Thank you for the pets. I will take it from here.'),
        l(Speaker.patty, 'Take what?'),
        l(Speaker.alvie, 'The franchise.'),
      ],
      Ending.healthy => [
        l(Speaker.patty, 'Huh. That salad was... crunchy.'),
        l(Speaker.alvie, 'Oh no. She liked it.'),
      ],
      // The building goes quiet. Everyone celebrates. Then Linda gets up.
      Ending.corporate => [
        l(Speaker.patty, 'Order up. Corporate, well done.'),
        l(Speaker.alvie, 'Now. About my unpaid wages.'),
      ],
      Ending.mothership => [
        l(Speaker.patty, 'That was the last pickle.'),
        l(Speaker.alvie, 'Was it, though?'),
      ],
    });
  }

  void _updateOutro(double dt) {
    final which = _outroEnding;
    if (which == null) return;
    _outroT += dt;
    final talked = banter.idle;
    final minimum = which == Ending.healthy ? 2.6 : 3.4;
    if (!((_outroT >= minimum && talked) || _outroT >= minimum + 6)) return;
    _outroEnding = null;
    alienScene = null;
    banter.clear();
    _alvieLineT = 0;
    alvieSays.value = null;
    _pattyLineT = 0;
    pattySays = null;
    if (which == Ending.healthy) {
      startHealthyEnding();
    } else {
      _startVictory(which);
    }
  }

  /// One tiny alien, with his own way of moving.
  /// After hours: each alien's glow stick (null for none), and whether it's
  /// lit yet.
  static const _stickColors = [
    Color(0xFF5FF4FF), // the leader: cyan, steady
    Color(0xFFFF6BD9), // the eager one: pink, waved like a flag
    Color(0xFFA6FF5F), // the nervous one: green, once he dares
  ];

  /// A glow stick from [hand] at [angle] (0 = straight up). Lit ones get a
  /// soft, steady glow: nothing pulses or flashes.
  void _glowStick(
    Canvas canvas,
    Offset hand,
    double angle,
    double len,
    Color c, {
    bool lit = true,
  }) {
    final tip = hand + Offset(math.sin(angle) * len, -math.cos(angle) * len);
    if (lit) {
      canvas.drawLine(
        hand,
        tip,
        Paint()
          ..color = c.withValues(alpha: 0.3)
          ..strokeWidth = len * 0.45
          ..strokeCap = StrokeCap.round
          ..maskFilter = _effectsTier > 0
              ? MaskFilter.blur(BlurStyle.normal, len * 0.16)
              : null,
      );
    }
    canvas.drawLine(
      hand,
      tip,
      Paint()
        ..color = lit ? c : const Color(0xFF8A8F96)
        ..strokeWidth = math.max(2.0, len * 0.17)
        ..strokeCap = StrokeCap.round,
    );
    if (lit) {
      canvas.drawLine(
        hand,
        tip,
        Paint()
          ..color = const Color(0xBBFFFFFF)
          ..strokeWidth = math.max(0.8, len * 0.05)
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  /// A glowing bead (antenna tips).
  void _glowBead(Canvas canvas, Offset at, double r, Color c) {
    canvas.drawCircle(
      at,
      r * 2.3,
      Paint()
        ..color = c.withValues(alpha: 0.28)
        ..maskFilter = _effectsTier > 0
            ? MaskFilter.blur(BlurStyle.normal, r * 1.1)
            : null,
    );
    canvas.drawCircle(at, r, Paint()..color = c);
    canvas.drawCircle(
      at - Offset(r * 0.3, r * 0.3),
      r * 0.38,
      Paint()..color = const Color(0xDDFFFFFF),
    );
  }

  void _drawTinyAlien(
    Canvas canvas,
    TinyAlien a,
    double height, {
    int stick = 0, // 0 none, 1 lit, 2 not cracked yet
  }) {
    if (!a.visible) return;
    final img = art[a.sprite];
    final m = MotionPrefs.scale;
    final h =
        height *
        switch (a.sprite) {
          'alien_tumble' => 0.95,
          'alien_getup' => 0.8,
          _ => 1.0,
        };
    final w = h * img.width / img.height;
    final onGround = a.pose != AlienPose.falling;
    final perched = a.y < _lindaGroundY - 2 && a.pose != AlienPose.falling;
    if (onGround && !perched) {
      _contactShadow(canvas, Offset(a.x, a.y - 1), height * 0.45);
    }
    final phase = a.stride / (height * 0.32) * math.pi;
    final moving = a.pose == AlienPose.walking || a.pose == AlienPose.running;
    // The leader walks tall; the eager one bounces; the nervous one barely
    // lifts his feet.
    final bounce = switch (a.role) {
      AlienRole.leader => 0.06,
      AlienRole.eager => 0.15,
      AlienRole.nervous => 0.04,
    };
    final bob = moving ? -math.sin(phase).abs() * height * bounce * m : 0.0;
    final waddle = moving ? math.sin(phase) * 0.09 * m : 0.0;
    final hop = a.hop > 0
        ? -math.sin((1 - a.hop / 0.35).clamp(0.0, 1.0) * math.pi) *
              height *
              0.35 *
              m
        : 0.0;
    // Standing about: the nervous one fidgets.
    final fidget = a.pose == AlienPose.standing && a.role == AlienRole.nervous
        ? math.sin(realTime * 13) * 0.03 * m
        : 0.0;
    canvas.save();
    if (onGround && !a.tumbling) {
      canvas.translate(a.x, a.y + bob + hop);
      final lean = switch (a.pose) {
        AlienPose.running => 0.12 * a.facing,
        AlienPose.walking when a.role == AlienRole.leader => 0.05 * a.facing,
        _ => 0.0,
      };
      canvas.rotate(waddle + lean + fidget);
      canvas.scale(a.facing.toDouble(), 1); // the art walks to the right
      _drawImage(canvas, img, Rect.fromLTWH(-w / 2, -h, w, h));
      _drawAccessory(canvas, a, w, h);
      if (afterHours) {
        // Antenna tip, glowing; and a glow stick, waved his own way.
        _glowBead(
          canvas,
          Offset(w * 0.19, -h * 0.97),
          math.max(1.6, height * 0.05),
          const Color(0xFFB6FF7A),
        );
        if (stick > 0) {
          final swing = switch (a.role) {
            AlienRole.leader => 0.35 + math.sin(realTime * 2.2) * 0.35 * m,
            AlienRole.eager => math.sin(realTime * 6.5) * 0.9 * m,
            // At arm's length, trembling slightly.
            AlienRole.nervous => 1.25 + math.sin(realTime * 20) * 0.04 * m,
          };
          _glowStick(
            canvas,
            Offset(w * 0.28, -h * 0.5),
            swing,
            height * 0.42,
            _stickColors[a.index % 3],
            lit: stick == 1,
          );
        }
      }
    } else {
      final cy = onGround ? a.y - w / 2 : a.y - h / 2;
      canvas.translate(a.x, cy);
      canvas.rotate(a.rotation);
      _drawImage(
        canvas,
        img,
        Rect.fromCenter(center: Offset.zero, width: w, height: h),
      );
    }
    canvas.restore();
    // A tiny scorecard on a stick.
    if (a.card != null && a.cardUp > 0) {
      final up = Curves.easeOutBack.transform(a.cardUp.clamp(0.0, 1.0));
      final cw = height * 0.62, ch = height * 0.42;
      final top = a.y + hop - h - ch - height * 0.25 * up;
      final r = Rect.fromLTWH(a.x - cw / 2 + a.facing * w * 0.2, top, cw, ch);
      canvas.drawLine(
        Offset(r.center.dx, r.bottom),
        Offset(r.center.dx, a.y + hop - h * 0.55),
        Paint()
          ..strokeWidth = 1.5
          ..color = const Color(0xFF5A4030),
      );
      canvas.drawRect(r, Paint()..color = const Color(0xFFFFFDF5));
      canvas.drawRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0xFF2B1A0E),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: a.card,
          style: TextStyle(
            fontFamily: 'SpecialElite',
            fontSize: ch * 0.62,
            color: const Color(0xFF1A0E06),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, r.center - Offset(tp.width / 2, tp.height / 2));
    }
  }

  static const _accessoryInk = Color(0xFF2B1A0E);

  /// The aliens' earned accessory, drawn over the unchanged sprite in its
  /// own space (feet at 0, head at -h, facing right). Upright poses only.
  void _drawAccessory(Canvas canvas, TinyAlien a, double w, double h) {
    final acc = _accessory;
    if (acc == AlienAccessory.none) return;
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, h * 0.018)
      ..color = _accessoryInk;
    switch (acc) {
      case AlienAccessory.none:
        break;
      case AlienAccessory.poolFloatie:
        // Only the smallest (the nervous one) wears it. He insists.
        if (a.role != AlienRole.nervous) return;
        final r = Rect.fromCenter(
          center: Offset(0, -h * 0.3),
          width: w * 1.05,
          height: h * 0.16,
        );
        canvas.drawOval(
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = h * 0.08
            ..color = const Color(0xFFFF8AB8),
        );
        for (var i = 0; i < 4; i++) {
          canvas.drawArc(
            r,
            i * math.pi / 2,
            0.45,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = h * 0.08
              ..color = const Color(0xFFFFF4F8),
          );
        }
      case AlienAccessory.nameTag:
        final r = Rect.fromLTWH(-w * 0.12, -h * 0.5, w * 0.3, h * 0.1);
        canvas.drawRect(r, Paint()..color = const Color(0xFFFFFDF5));
        canvas.drawRect(
          Rect.fromLTWH(r.left, r.top, r.width, r.height * 0.35),
          Paint()..color = const Color(0xFFD23C30),
        );
        canvas.drawRect(r, ink);
      case AlienAccessory.shades:
        final y = -h * 0.66;
        final p = Paint()..color = const Color(0xFF15161A);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(-w * 0.12, y, w * 0.26, h * 0.07),
            Radius.circular(h * 0.03),
          ),
          p,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.18, y, w * 0.26, h * 0.07),
            Radius.circular(h * 0.03),
          ),
          p,
        );
        canvas.drawLine(
          Offset(w * 0.12, y + h * 0.02),
          Offset(w * 0.2, y + h * 0.02),
          p..strokeWidth = math.max(0.8, h * 0.015),
        );
      case AlienAccessory.hardHat:
        final r = Rect.fromCenter(
          center: Offset(w * 0.08, -h * 0.84),
          width: w * 0.62,
          height: h * 0.26,
        );
        final hat = Paint()..color = const Color(0xFFFFC832);
        canvas.drawArc(r, math.pi, math.pi, true, hat);
        canvas.drawArc(r, math.pi, math.pi, true, ink);
        final brim = Rect.fromLTWH(
          r.left - w * 0.06,
          r.center.dy - h * 0.01,
          r.width + w * 0.12,
          h * 0.035,
        );
        canvas.drawRect(brim, hat);
        canvas.drawRect(brim, ink);
      case AlienAccessory.necktie:
        final top = -h * 0.5;
        final tie = Path()
          ..moveTo(w * 0.02, top)
          ..lineTo(w * 0.1, top)
          ..lineTo(w * 0.12, top + h * 0.17)
          ..lineTo(w * 0.06, top + h * 0.22)
          ..lineTo(0, top + h * 0.17)
          ..close();
        canvas.drawPath(tie, Paint()..color = const Color(0xFFC0282E));
        canvas.drawPath(tie, ink);
      case AlienAccessory.fishbowl:
        final c = Offset(w * 0.06, -h * 0.68);
        final r = h * 0.36;
        canvas.drawCircle(c, r, Paint()..color = const Color(0x55BFEFFF));
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1, h * 0.025)
            ..color = const Color(0xCCE8FBFF),
        );
        // The shine.
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r * 0.72),
          math.pi * 1.1,
          0.7,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1, h * 0.03)
            ..color = const Color(0xDDFFFFFF),
        );
    }
  }

  /// Read once per frame from the save (cheap: a prefs lookup).
  AlienAccessory get _accessory => data.alienAccessory;

  void _drawAlienScene(Canvas canvas) {
    final s = alienScene;
    if (s == null) return;
    if (s.kind == AlienSceneKind.gasPump) _drawPump(canvas, s);
    if (s.kind == AlienSceneKind.glowParty && s.nervousDropped) {
      // His glow stick, where he dropped it, still glowing.
      _glowStick(
        canvas,
        Offset(s.dropX, s.groundY - 2),
        1.5,
        s.height * 0.42,
        _stickColors[2],
      );
    }
    for (final a in s.aliens) {
      final glowing = afterHours || s.kind == AlienSceneKind.glowParty;
      _drawTinyAlien(
        canvas,
        a,
        s.height,
        stick: !glowing
            ? 0
            : (a.role != AlienRole.nervous
                  ? 1
                  : (s.kind != AlienSceneKind.glowParty
                        ? 1
                        : (s.nervousDropped ? 0 : (s.nervousLit ? 1 : 2)))),
      );
    }
    if (s.spray > 0.01) {
      // Fuel everywhere except the saucer.
      final paint = Paint()
        ..color = Color.fromRGBO(196, 150, 40, 0.75 * s.spray);
      for (var i = 0; i < 14; i++) {
        final k = (s.t * 1.7 + i / 14) % 1;
        final ang = -math.pi / 2 + math.sin(i * 2.3 + s.t * 3) * 1.4;
        final r = k * s.height * 1.5;
        canvas.drawCircle(
          Offset(
            s.nozzleX + math.cos(ang) * r,
            s.nozzleY + math.sin(ang) * r + k * k * s.height * 0.9,
          ),
          s.height * 0.05 * (1 - k * 0.5),
          paint,
        );
      }
    }
  }

  /// A rusty little pump (drawn, so it sits at the aliens' scale).
  void _drawPump(Canvas canvas, AlienScene s) {
    final h = s.pumpH, w = h * 0.42;
    final body = Rect.fromLTWH(s.pumpX - w / 2, s.groundY - h, w, h);
    _contactShadow(canvas, Offset(s.pumpX, s.groundY - 1), w * 0.9);
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = const Color(0xFF2B1A0E);
    final rr = RRect.fromRectAndRadius(body, Radius.circular(w * 0.18));
    canvas.drawRRect(rr, Paint()..color = const Color(0xFFA0472C));
    canvas.drawRRect(rr, ink);
    canvas.drawRect(
      Rect.fromLTWH(
        body.left + w * 0.18,
        body.top + h * 0.14,
        w * 0.64,
        h * 0.2,
      ),
      Paint()..color = const Color(0xFFE8DDBE),
    );
    canvas.drawRect(
      Rect.fromLTWH(body.left, body.top + h * 0.5, w, h * 0.12),
      Paint()..color = const Color(0xFF6E2E1C),
    );
    // The hose, sagging from the pump to wherever the nozzle is.
    final from = Offset(body.left + w * 0.1, body.top + h * 0.55);
    final to = Offset(s.nozzleX, s.nozzleY);
    final sag = Offset(
      (from.dx + to.dx) / 2,
      math.max(from.dy, to.dy) + s.height * 0.5,
    );
    canvas.drawPath(
      Path()
        ..moveTo(from.dx, from.dy)
        ..quadraticBezierTo(sag.dx, sag.dy, to.dx, to.dy),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2, s.height * 0.06)
        ..color = const Color(0xFF231814),
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: to,
        width: s.height * 0.22,
        height: s.height * 0.12,
      ),
      Paint()..color = const Color(0xFF3A3A3A),
    );
  }

  void _updateAliens(double dt) {
    final p = aliens;
    if (p == null) return;
    final before = [for (final a in p.aliens) a.pose];
    p.update(dt);
    _aliensUpT = p.allLanded ? _aliensUpT + dt : 0;
    for (var i = 0; i < p.aliens.length; i++) {
      final now = p.aliens[i].pose;
      if (now == before[i]) continue;
      switch (now) {
        case AlienPose.falling:
          sound.play(Sfx.alienPop, volume: 0.6, rate: 1 + i * 0.08);
        case AlienPose.sprawled:
          sound.play(Sfx.thud, volume: 0.3);
        case AlienPose.standing when i == 0:
          // The leader gets up and confers with nobody in particular.
          voice.alien();
        case AlienPose.tripped:
          if (!voice.alien(squeak: true)) {
            sound.play(Sfx.alienEep, volume: 0.6);
          }
          sound.play(Sfx.thud, volume: 0.25);
        default:
          break;
      }
    }
    if (p.done) {
      aliens = null;
      _aliensUpT = 0;
    }
  }

  /// Tiny, harmless and in the background: not targets, can't be tapped.
  void _drawAliens(Canvas canvas) {
    final p = aliens;
    if (p == null) return;
    for (final a in p.aliens) {
      _drawTinyAlien(canvas, a, p.height);
    }
  }

  /// Called by the shop: Alvie notices big purchases.
  void onPurchase(Weapon w) {
    if (w.cost >= 500) alvieSay(AlvieMoment.expensivePurchase, force: true);
  }

  Offset _hatSlot(int i) =>
      Offset(safeArea.left + 20 + i * 36.0 + 15, _hudTop + 76 + 9);

  void _triggerGameOver() {
    // Rare encounters pack up when the run ends.
    alienScene = null;
    _storyUfoIn = null;
    _ufo = null;
    _ufoVictim = null;
    if (_rareKind == 1) _rareKind = 0;
    _vendingTime = 0;
    sound.play(Sfx.gameOver);
    voice.shout(Sfx.pattyGameOver.file);
    gameOverCountdown = 1.8;
    highNoonRemaining = 0;
    if (isFever) _endFever();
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
    if (_demoHuman && !_botHarness) {
      _botRuns += 1;
      debugPrint(
        'HUMANBOT run=$_botRuns wave=$wave part=${wavePart.name} '
        'score=$score time=${(realTime - _runStartedAt).toStringAsFixed(0)}s '
        'cause=${lastDeathCause.name} salads=$saladsShot hits=${_botHits.join(',')}',
      );
      _botHits.clear();
      Future<void>.delayed(const Duration(milliseconds: 600), () {
        startRun();
        _runStartedAt = realTime;
      });
    }
    lastChapter = chapter; // RETRY CHAPTER starts here
    lastRunNight = nightRun;
    _checkOutfits();
    final rankNow = data.employeeRank;
    if (rankNow != _rankAtStart) {
      _announce('PROMOTED: $rankNow', 'Same pay. Bigger name tag.', news: true);
    }
    data.save.recordModifierScore(ShiftModifier.keyFor(runModifiers), score);
    gameOverCountdown = null;
    _letterboxWanted = false;
    if (!shotASalad && score >= Tuning.noSaladsBadgeScore) {
      _earn(Badge.noSaladsAllowed, announce: false);
    }
    final isNew = data.recordRun(score: score, gold: goldEarned, wave: wave);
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
      traitor: traitor,
      nextGoal: data.nextGoal(),
      weaponNote: aimSaves > 0
          ? '${weapon.title.toUpperCase()} SAVED $aimSaves '
                '${aimSaves == 1 ? 'SHOT' : 'SHOTS'}'
          : null,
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
    _enter(GameState.gameOver);
    final runs = data.completeRun();
    if (runs >= Tuning.ratePromptAfterRuns && !data.ratePromptDone) {
      _ratePromptIn = 2.6;
    }
  }

  /// The death, in one sentence, written from how she actually died.
  /// This is the line the receipt is built around.
  String _epitaph() => fatalLine(
    cause: lastDeathCause,
    wave: wave,
    blind: _diedBlind,
    greedy: _diedGreedy,
    thrown: _lastThrown,
    firstShift: _firstShift,
    time: DateTime.now(),
    pick: _rng.nextInt,
  );

  /// Pure, so it can be tested: what killed her, said once, deadpan.
  static String fatalLine({
    required DeathCause cause,
    required int wave,
    bool blind = false,
    bool greedy = false,
    String? thrown,
    bool firstShift = false,
    DateTime? time,
    int Function(int max)? pick,
  }) {
    // One sentence. If it needs a comma and a moral, it's too long.
    // The salad rule is the whole game. It always wins.
    if (cause == DeathCause.salad) {
      return firstShift
          ? 'There was one salad. She shot it.'
          : 'She shot the salad.';
    }
    // The second salad.
    if (cause == DeathCause.shotCustomer) return 'She shot the customer.';
    if (greedy) return 'She said yes to Supersize.';
    if (cause == DeathCause.customer) {
      return switch (thrown) {
        'thrown_fries' => 'Killed by a large fry.',
        'thrown_bag' => 'Killed by a paper bag.',
        'thrown_ranch_cup' => 'Killed by a cup of ranch.',
        'thrown_receipt' => 'Killed by a receipt.',
        _ => 'Killed by a complaint.',
      };
    }
    if (blind) return 'Ranch on the lens. She never saw it.';
    return switch (cause) {
      DeathCause.boss => "Trampled by the Manager's Special.",
      DeathCause.doubleBacon => 'Flattened by a Double Bacon Melt.',
      DeathCause.slider => 'Swarmed by sliders.',
      DeathCause.classic => 'Run over by a plain cheeseburger.',
      _ => 'The drive-thru won.',
    };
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
      DeathCause.shotCustomer => [
        'The cowgirl shot a customer. I was the customer. 1 star.',
      ],
      DeathCause.salad => [
        'Shot a Caesar salad by mistake. Ruined my whole $day.',
        'Shot a Caesar salad. Ruined my whole week.',
        'The salad was the only healthy thing here and I shot it.',
      ],
      DeathCause.boss => [
        'Flattened by a Triple-Decker. Service was too fast.',
        "Ordered the Manager's Special. It ordered me.",
      ],
      DeathCause.slider => ['Ordered sliders. They ordered me. Tiny but rude.'],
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
      (TargetKind.miniSlider, 'Mini Slider'),
      (TargetKind.sliderBox, 'Slider Box Opened'),
      (TargetKind.ninetyNine, '99c Special'),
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
        ReceiptLine('${customersShot}x Customer Shot', '-$customersShot HAT'),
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
    if (runModifiers.isNotEmpty) {
      lines.add(
        ReceiptLine(
          '${runModifiers.length}x Shift Modifier',
          'x${ShiftModifier.goldFor(runModifiers).toStringAsFixed(1)} GOLD',
        ),
      );
    }
    if (pettyCrits > 0) {
      lines.add(ReceiptLine('${pettyCrits}x Petty Crit', 'WORTH IT'));
    }
    if (traitor) {
      lines.add(
        const ReceiptLine('1x Kale Smoothie (Lg)', 'FOREVER', fatal: true),
      );
    }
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
      case DeathCause.slider:
        lines.add(const ReceiptLine('1x Slider Swarm', 'FATAL', fatal: true));
      case DeathCause.boss:
        lines.add(
          const ReceiptLine('1x Triple-Decker Trample', 'FATAL', fatal: true),
        );
      case DeathCause.customer:
        lines.add(
          const ReceiptLine('1x Death By Complaint', 'FATAL', fatal: true),
        );
      case DeathCause.salad:
      case DeathCause.shotCustomer:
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
        realTime < _nextHighNoonAt ||
        isFever ||
        streak < Tuning.highNoonStreak ||
        gameOverCountdown != null) {
      return;
    }
    streak = 0;
    _alvieBounce = 1; // Alvie hops for the High Noon streak
    highNoonRemaining = Tuning.highNoonDuration;
    _nextHighNoonAt = realTime + Tuning.highNoonDuration + 20;
    sound.play(Sfx.highNoonWhistle);
    haptics.success();
    // No banner: the whistle, the slow-down and the letterbox say it. A
    // small caption in the bar tells newcomers what it's worth.
  }

  void _startFever() {
    if (gameOverCountdown != null) return;
    final wasFever = isFever;
    feverRemaining = Tuning.feverDuration;
    highNoonRemaining = 0;
    streak = 0;
    if (!wasFever) {
      alvieSay(AlvieMoment.fever);
      _livesAtFeverStart = lives;
      for (final t in targets) {
        _applyLook(t);
      }
      sound.setFever(true);
      final yeehaw = _rng.nextBool();
      voice.shout(yeehaw ? Sfx.pattyYeehaw.file : Sfx.pattyEatMustard.file);
      popups.add(
        _obtainPopup(
          yeehaw ? 'YEE-HAW!' : 'EAT MUSTARD, YOU PATTY!',
          size.x / 2,
          _pattyFeet - _pattyHeight - 20,
          color: const Color(0xFFFFE01A),
          size: 22,
        ),
      );
    }
    haptics.bossHit();
    _redFlash(0.5);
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
    sound.play(Sfx.feverEnd, volume: 0.7);
    feverRemaining = 0;
    sound.setFever(false);
    for (final t in targets) {
      _applyLook(t);
    }
  }

  // ------------------------------------------------------------------
  // Boss wave 1: The Manager's Special
  // ------------------------------------------------------------------

  /// 0..1: how settled the scenery is (rises in busy moments).
  double _calmScene = 0;
  int _secretBoss = 0;
  bool _bossWound = false;
  int _secretPhase = 0;
  double _secretAttack = 0;
  final List<Target> _cartelGuards = [];
  String get _secretBossName => switch (_secretBoss) {
    1 => 'BURGER CARTEL',
    2 => 'DRIVE-THRU DEMON',
    3 => 'FDA VIOLATION',
    _ => "THE MANAGER'S SPECIAL",
  };

  void _updateSecretBoss(double dt) {
    final t = boss;
    if (_secretBoss == 0 || t == null || t.dead) return;
    _secretAttack -= dt;
    // The same tell as the Angry Customer: a "!" and a wind-up whoosh a
    // beat before every throw, so each attack can be seen coming.
    if (_secretBoss != 1 &&
        !_bossWound &&
        _secretAttack <= Tuning.customerWindUp) {
      _bossWound = true;
      popups.add(
        _obtainPopup(
          '!',
          t.x,
          t.y - t.baseHeight * t.scale * 0.55,
          color: const Color(0xFFFF6B4A),
          size: 30,
        ),
      );
      sound.play(Sfx.whoosh, volume: 0.25, rate: 0.6);
    }
    if (_secretAttack > 0) return;
    _bossWound = false;
    _secretAttack = _secretBoss == 1 ? 5.5 : (_secretBoss == 2 ? 2.6 : 3.4);
    if (_secretBoss == 1) {
      _cartelGuards.removeWhere((g) => g.dead || !targets.contains(g));
      if (_cartelGuards.length < 2) {
        final before = targets.length;
        _spawn(TargetKind.classic);
        if (targets.length > before) _cartelGuards.add(targets.last);
      }
    } else if (_secretBoss == 2) {
      _lobDebris(
        _rng.nextBool() ? 'thrown_receipt' : 'thrown_bag',
        size.x * 0.14,
        Offset(t.x, t.y),
      );
    } else {
      _lobDebris(
        _secretPhase == 0 ? 'thrown_fries' : 'thrown_ranch_cup',
        size.x * 0.12,
        Offset(t.x, t.y),
      );
    }
  }

  void _announceBoss() {
    sound.play(Sfx.orderBell); // order up
    _secretBoss = nightShift && _rng.nextDouble() < 0.25
        ? 1 + _rng.nextInt(3)
        : 0;
    _secretPhase = 0;
    _secretAttack = 1;
    _cartelGuards.clear();
    if (_secretBoss != 0) {
      data.save.discover('boss.secret.$_secretBoss');
      _announce(_secretBossName, switch (_secretBoss) {
        1 => 'Clear the bodyguards first.',
        2 => 'Your receipt is your problem.',
        _ => 'This burger failed inspection.',
      });
      sound.play(Sfx.siren);
      haptics.warning();
      return;
    }
    final themed = _placeBoss;
    if (themed != null) data.save.discover('boss.${propField.location.name}');
    banners.add(
      GameBanner(
        themed?.name ??
            (wave == finalWave
                ? 'THE FINAL ORDER\nAPPROACHES.'
                : "THE MANAGER'S SPECIAL\nAPPROACHES."),
        subtitle: themed?.subtitle ?? '$_bossHp TAPS. NO SUBSTITUTIONS.',
        size: 26,
        duration: Tuning.bossWarning,
        blink: true,
        band: const Color(0xFF8C0A08),
      ),
    );
    sound.play(Sfx.siren);
    haptics.warning();
    _redFlash(0.6);
  }

  void _spawnBoss() {
    _alvieStartled();
    final w = size.x;
    final mega = wave == finalWave;
    final width = mega ? math.min(w * 0.9, 470.0) : math.min(w * 0.8, 420.0);
    final t =
        _makeTarget(
            TargetKind.boss,
            _secretBoss == 3
                ? 'fever_double'
                : (_aboard && art.hasCustom('boss_final_pickle'))
                ? 'boss_final_pickle'
                : 'boss_triple_decker',
            width,
            motion: Motion.road,
            hp: _bossHp,
          )
          ..startX = vanishX
          ..endX = w / 2
          ..duration =
              (mega ? 13.0 : 12.0) /
              pace // a boss fight should last 8-13 seconds
          ..minScale = 0.42;
    t
      ..x = vanishX
      ..y = horizonY
      ..scale = t.minScale;
    // The extended story's places each dress the Triple-Decker their way.
    final themed = _placeBoss;
    if (themed != null) {
      t
        ..flag = themed.flag
        ..tint = themed.tint
        ..tintAmount = themed.tint == null ? 0 : 0.28
        ..floatie = propField.location == Location.motel;
      if (propField.location == Location.area57) {
        t
          ..scanAt = Tuning.scanAt
          ..scanHold = Tuning.scanHold * 2; // a long look, a free volley
      }
      // The Final Pickle floats too (slowly, it's enormous).
      if (_aboard) t.zeroG = true;
    }
    targets.add(t);
    boss = t;
  }

  /// The boss each extended-story place sends on its third wave: the same
  /// Triple-Decker the player knows (same taps, same rules), in costume,
  /// bringing the place's idea along as its side order.
  ({String name, String subtitle, String flag, Color? tint})? get _placeBoss =>
      !storyExpansion
      ? null
      : switch (propField.location) {
          Location.motel => (
            name: 'THE DEEP END\nCHECKS IN.',
            subtitle: 'A TRIPLE-DECKER ON A POOL FLOAT. $_bossHp TAPS.',
            flag: 'DO NOT DISTURB',
            tint: const Color(0xFF6FD3FF),
          ),
          Location.grocery => (
            name: 'CLEANUP ON\nAISLE FIVE.',
            subtitle: 'THE BULK BUY. $_bossHp TAPS. NO COUPONS.',
            flag: 'BULK',
            tint: null,
          ),
          Location.area57 => (
            name: 'SUBJECT 57\nHAS ESCAPED.',
            subtitle: 'IT STOPS AT THE SCANNER. $_bossHp TAPS.',
            flag: 'CLASSIFIED',
            tint: const Color(0xFF9DFF9A),
          ),
          Location.factory => (
            name: 'THE PICKLE PRESS\nIS ONLINE.',
            subtitle: 'FAILED QUALITY CONTROL. $_bossHp TAPS.',
            flag: 'QA FAIL',
            tint: const Color(0xFF7FCB4A),
          ),
          Location.corporate => (
            name: 'THE EXECUTIVE\nWILL SEE YOU NOW.',
            subtitle: 'FINAL REVIEW. $_bossHp TAPS. NO APPEALS.',
            flag: 'CEO',
            tint: const Color(0xFFFFD36B),
          ),
          Location.mothership => (
            name: 'THE FINAL PICKLE\nIS LOOSE.',
            subtitle: 'IT RUNS THE BURGER ARMY. $_bossHp TAPS.',
            flag: 'COMMANDER',
            tint: null,
          ),
          _ => null,
        };

  @visibleForTesting
  void debugDefeatBoss() {
    final b = boss;
    if (b == null || b.dead) return;
    b.hp = 1;
    _damageBoss(b, Offset(b.x, b.y));
  }

  void _damageBoss(Target t, Offset p) {
    if (_secretBoss == 1 &&
        _cartelGuards.any((g) => !g.dead && targets.contains(g))) {
      popups.add(_obtainPopup('BODYGUARDS FIRST!', t.x, t.y - 35, size: 15));
      haptics.tap();
      return;
    }
    t.hp -= weapon.bossDamage;
    t.hitReact(p.dx, strength: 0.6); // heavy: barely budges
    if (weapon.bossDamage > 1) {
      // The Ketchup Cannon's heavy shot: show it doing double.
      popups.add(
        _obtainPopup(
          'x${weapon.bossDamage}',
          p.dx + rand(-10, 10),
          p.dy - 30,
          size: 15,
          color: weapon.flashColor,
        ),
      );
    }
    if (_secretBoss == 3 && _secretPhase == 0 && t.hp <= _bossHp ~/ 2) {
      _secretPhase = 1;
      t.asset = 'fever_burger_alt';
      _secretAttack = 0;
      _announce('MUTATION DETECTED', 'Definitely not food safe.');
    }
    score += 5 * multiplier;
    earnedBy[TargetKind.boss] =
        (earnedBy[TargetKind.boss] ?? 0) +
        5 * multiplier; // counted on the boss line
    _flashTarget(t);
    t.freeze = 0.04; // hit-stop
    t.progress = math.max(0, t.progress - weapon.knockback * 0.35);
    _toppingBurst(p);
    _weaponSplat(p, 0.5);
    sound.play(Sfx.burgerSplat, volume: 0.7, rate: rand(0.85, 1.1));
    haptics.bossHit();
    _shakeLight(weapon.shake + 3);
    if (t.hp > 0) return;

    _boardRattle = 1; // the wanted board rattles when a boss goes down
    sound.play(Sfx.bossDown);
    voice.shout(Sfx.pattyBossKill.file);
    _bossBeaten = true;
    // KILL-CAM: freeze-frame-ish slow-mo and a punch-in on the final blow.
    _killCam = _killCamLength;
    // Grab the punch-in frame once the zoom has landed.
    if (!_botHarness) {
      Future<void>.delayed(const Duration(milliseconds: 380), _captureKillCam);
    }
    _killCamAt = Offset(t.x, t.y);
    _whiteFlash(data.reducedFlashing ? 0.25 : 0.9);
    _shakeHeavy();
    haptics.success();
    _gust(4); // ...and the wind picks up the wreckage
    final reward = TargetKind.boss.reward;
    final points = reward.$1 * multiplier;
    final secretBonus = _secretBoss == 0 ? 0 : 40 + 20 * _secretBoss;
    debugKillGold += _addScore(
      points,
      reward.$2 + secretBonus,
      Offset(t.x, t.y),
    );
    if (_secretBoss != 0) {
      data.save.discover('boss.secret.$_secretBoss.defeated');
      data.save.discover('document.boss_$_secretBoss');
      _announce(
        '$_secretBossName DEFEATED',
        '+${baseGold(secretBonus)} bonus base gold',
      );
      for (final guard in _cartelGuards) {
        if (!guard.dead) guard.kill(DeathStyle.fade);
      }
      _cartelGuards.clear();
    }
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
        subtitle: '+$points  ·  +${baseGold(reward.$2)} GREASY GOLD',
        font: GameText.deadpan,
        color: const Color(0xFFFFCC4D),
        duration: 1.4,
      ),
    );
    _earn(Badge.burgerBrawler);
    haptics.success();
    _shakeLight(10);
    _checkHighNoon();
  }

  // ------------------------------------------------------------------
  // Boss wave 2: The Angry Customer
  // ------------------------------------------------------------------

  void _announceCustomer() {
    sound.play(Sfx.orderBell);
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
    _redFlash(0.6);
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
    customerThrowTotal = _diff.customerThrows > 0
        ? _diff.customerThrows
        : (wave >= 9 ? Tuning.customerThrows : Tuning.customerFirstThrows);
    customerThrowsLeft = customerThrowTotal;
    // Each visit starts her patience afresh: leftover complaints from her
    // first visit made the second cost a hat almost at once.
    complaints = 0;
    _customerWound = false;
    customerShotDown = 0;
    customerThrowTimer = 1;
    customerLeaving = false;
    complaintsThisWave = 0;
    sound.play(Sfx.karenManager);
    popups.add(
      _obtainPopup(
        'I WANT TO SPEAK TO THE FRONTIER MANAGER!',
        w / 2,
        t.baseY - t.baseHeight * 0.6,
        size: 14,
        font: GameText.deadpan,
      ),
    );
  }

  int get _complaintsPerHat => _diff.complaintsPerHat > 0
      ? _diff.complaintsPerHat
      : (wave >= 9 ? Tuning.complaintsPerHat : Tuning.complaintsPerHatFirst);

  void _updateCustomer(double dt) {
    final c = customer;
    if (c == null || c.dead) {
      _finishCustomerWave();
      return;
    }
    if (customerLeaving) return;
    customerThrowTimer -= dt;
    // The tell: a beat before every throw she rears back and a "!" pops,
    // so each one can be seen coming.
    if (!_customerWound &&
        customerThrowsLeft > 0 &&
        customerThrowTimer <= Tuning.customerWindUp) {
      _customerWound = true;
      popups.add(
        _obtainPopup(
          '!',
          c.x - c.baseWidth * 0.3,
          c.y - c.baseHeight * 0.45,
          color: const Color(0xFFFF6B4A),
          size: 30,
        ),
      );
      sound.play(Sfx.whoosh, volume: 0.25, rate: 0.6);
    }
    if (customerThrowTimer <= 0 && customerThrowsLeft > 0) {
      _customerWound = false;
      _customerThrows(c);
      customerThrowsLeft -= 1;
      // Tuned with the human-like bot: the first meeting was a wall.
      // Her second visit is a step up, not a wall (it was 18 throws at
      // 0.6-0.9 s: 96% of average players died there).
      // (With real reactions, a throw a second was a wall: 27 of 28
      // realistic players died to her first visit. docs/DIFFICULTY.md)
      customerThrowTimer = wave >= 9
          ? rand(Tuning.customerGap.$1, Tuning.customerGap.$2)
          : rand(Tuning.customerGap.$1 + 0.1, Tuning.customerGap.$2 + 0.1);
    }
    final inFlight = targets.any((t) => t.kind == TargetKind.debris && !t.dead);
    if (customerThrowsLeft <= 0 && !inFlight) {
      customerLeaving = true;
      c
        ..leaving = true
        ..flingDir =
            1 // storms off to the right, picking up speed
        ..speed = size.x * 0.6;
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
      // A fry volley: two fries, the same both visits.
      const n = 2;
      for (var i = 0; i < n; i++) {
        // (0.1 of the screen was a hard target to hit in the air.)
        _lobDebris('thrown_fries', w * 0.12, hand, slow: 1 + i * 0.3);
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
        _obtainPopup(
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
    sound.play(Sfx.whoosh, volume: 0.5, rate: rand(0.85, 1.2));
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
    final line =
        t.lookAsset == 'hazard_soggy_salad' || t.lookAsset == 'glow_salad'
        ? 'SALAD EXCEPTION.'
        : const [
            'DENIED.',
            'NO REFUNDS.',
            'RETURN TO SENDER.',
            'NOT TODAY.',
          ][_rng.nextInt(4)];
    popups.add(
      _obtainPopup(
        line,
        t.x,
        t.y - 30,
        color: const Color(0xFFFFCC4D),
        size: 15,
      ),
    );
    sound.play(Sfx.burgerSplat, volume: 0.6, rate: 1.3);
    haptics.splat();
    t.kill();
    _checkHighNoon();
  }

  void _debrisHitPatty(Target t) {
    _lastHitAge = t.age;
    sound.play(Sfx.thud);
    t.kill(DeathStyle.fade);
    _explode(TargetKind.debris, Offset(t.x, t.y), intensity: 0.6);
    if (t.lookAsset == 'thrown_ice_cream') {
      // Freezes never chain: right after a thaw you get a fair window to
      // shoot back (the bot runs showed back-to-back freezes as a lockout).
      if (_freezeImmune > 0) {
        popups.add(_obtainPopup('COLD.', size.x / 2, groundY - 60, size: 16));
        return;
      }
      _freezeWeapon('BRAIN FREEZE.');
      return;
    }
    if (t.lookAsset == 'thrown_bolt') {
      popups.add(_obtainPopup('BONK.', size.x / 2, groundY - 60, size: 18));
      streak = 0;
      return;
    }
    complaints += 1;
    complaintsThisWave += 1;
    complaintsTotal += 1;
    streak = 0;
    popups.add(
      _obtainPopup('COMPLAINT FILED.', size.x / 2, groundY - 60, size: 16),
    );
    _redFlash(0.35);
    haptics.splat();
    if (complaints >= _complaintsPerHat) {
      complaints = 0;
      _lastThrown = t.lookAsset;
      _loseLife(DeathCause.customer);
    }
  }

  /// The customer is the second salad: shooting her costs a hat, the same
  /// sting, the same way. She says it; Alvie says the mistake.
  double _customerGrace = 0;
  void _shotCustomer(Target t) {
    _flashTarget(t);
    if (realTime < _customerGrace) return; // one hat per mistake, not per tap
    _customerGrace = realTime + 1.0;
    final ever = data.save.getInt('yp.customersShot');
    final first = customersShot == 0 && ever == 0;
    customersShot += 1;
    data.save.setInt('yp.customersShot', ever + 1);
    streak = 0;
    highNoonRemaining = 0;
    customerThrowsLeft += 3; // and now she's calling corporate
    customerThrowTotal += 3;
    customerThrowTimer = 0.2;
    sound.play(Sfx.karenUnacceptable);
    sound.play(Sfx.saladFail, volume: 0.7);
    haptics.warning();
    _shakeHeavy();
    _redFlash(1);
    if (first) {
      _alvieLine('Really? A customer?');
    } else {
      alvieSay(AlvieMoment.customerShot, force: true);
    }
    _loseLife(DeathCause.shotCustomer, quiet: true);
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
    if (_hazardBusy) {
      // Chaos cooldown: something else is already ruining your day.
      t.kill(DeathStyle.pop);
      _explode(TargetKind.ranch, Offset(t.x, t.y), intensity: 0.5);
      popups.add(
        _obtainPopup(
          'LUCKY. NO RANCH.',
          t.x,
          t.y - 30,
          color: const Color(0xFFFFCC4D),
          size: 15,
        ),
      );
      return;
    }
    _lastHazard = realTime;
    t.kill(DeathStyle.pop);
    streak = 0;
    ranchOnLens += 1;
    highNoonRemaining = 0;
    sound.play(Sfx.ranchSplat, rate: 0.55);
    haptics.bossHit();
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
      return;
    }
    if (realTime - lastShotTime > Tuning.heatCoolDelay && heat > 0) {
      heat = math.max(0, heat - Tuning.heatCoolPerSecond * dt);
    }
  }

  void _clog() {
    if (clogged) return;
    clogged = true;
    _lastHazard = realTime;
    heat = 1;
    unclogProgress = 0;
    _clogStartedAt = realTime;
    sound.play(Sfx.ketchupClog, rate: 0.8);
    haptics.warning();
    popups.add(_obtainPopup('pffft.', muzzle.dx, muzzle.dy, size: 18));
  }

  /// One tap on a clogged gun: a firm smack on the bottle.
  void _registerUnclog(double amount) {
    if (!clogged) return;
    unclogProgress += amount;
    sound.play(Sfx.bottleShake, volume: 0.6, rate: rand(0.9, 1.3));
    _spray(
      'soft_dot',
      muzzle,
      3,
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
    alvieSay(AlvieMoment.unclog);
    clogged = false;
    _unclogAt = realTime;
    _lastHazard = realTime;
    heat = 0;
    unclogs += 1;
    data.bump(Stat.bottlesShaken);
    final quick = realTime - _clogStartedAt <= Tuning.quickUnclogSeconds;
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
    _shakeRhythmic();
    haptics.bossHit();
    banners.add(
      GameBanner(
        'SPLAT-RELOAD!',
        color: const Color(0xFFFFCC4D),
        size: 40,
        duration: 0.9,
        yFraction: 0.58,
      ),
    );
    if (quick) _earn(Badge.certifiedKetchupShaker);
    if (state == GameState.tutorial && tutorialStep == 3) _finishTutorial();
  }

  // ------------------------------------------------------------------
  // CRITICAL ERROR: ICE CREAM MACHINE BROKEN
  // ------------------------------------------------------------------

  /// True while any major disruption is active, or one ended under 4 seconds ago.
  bool get _hazardBusy =>
      clogged ||
      machineActive ||
      ranchGlobs.any((g) => g.opacity > 0.1) ||
      realTime - _lastHazard <
          Tuning.hazardCooldown * (_mod(ShiftModifier.oshaNightmare) ? 0.6 : 1);

  void _startIceCreamMachine() {
    _lastHazard = realTime;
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
    // It lands to one side, off the lane the burgers use; its unplug switch
    // sits on the inner side, always on screen.
    final right = rand(0, 1) < 0.5;
    final x = w * (right ? Tuning.machineEdgeX : 1 - Tuning.machineEdgeX);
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
      ..x = x + width * 0.52 * (right ? -1 : 1)
      ..y = plug.baseY - plug.dropHeight;
    targets.add(plug);
    machineSwitch = plug;
    machineLife = 0;
    machineSprayTimer = 0.8;
  }

  void _machineLanded(Target m) {
    _shakeHeavy();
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
      machine = null;
    }
  }

  void _tapUnplug(Target plug) {
    plug.tapsTaken += 1;
    _flashTarget(plug);
    haptics.tap();
    sound.play(Sfx.spatulaClang, volume: 0.5, rate: 1.5);
    if (plug.tapsTaken < Tuning.unplugTaps) {
      popups.add(
        _obtainPopup(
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

  /// Seconds of protection from another freeze (covers the freeze + 1.5 s).
  double _freezeImmune = 0;
  void _freezeWeapon(String why) {
    frozen = Tuning.freezeSeconds;
    _freezeImmune = Tuning.freezeSeconds + 1.5;
    _shakeHeavy();
    freezes += 1;
    streak = 0;
    sound.play(Sfx.freeze);
    haptics.warning();
    popups.add(
      _obtainPopup(
        why,
        size.x / 2,
        groundY - 70,
        color: const Color(0xFFBFE6FF),
        size: 18,
      ),
    );
    popups.add(
      _obtainPopup(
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
      _obtainPopup(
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
              (_inAction || state == GameState.tutorial)) {
            lowBatteryOutlaw = true;
            sound.play(Sfx.achievement);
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

  @visibleForTesting
  Rect get debugAlvieRect => _alvieRect;

  Rect get _alvieRect {
    final painted = _paintedAlvie;
    if (painted != null) return painted;
    final alvie = art['sidekick_alvie'];
    final aw = math.min(size.x * 0.26, 140.0);
    final ah = aw * alvie.height / alvie.width;
    final feet = size.y - safeArea.bottom - 4;
    return Rect.fromLTWH(aw * 0.45 - aw / 2, feet - ah, aw, ah);
  }

  bool get _canPetAlvie {
    if (state == GameState.title) {
      return overlays.isActive(ovTitle) &&
          keyArt.value == KeyArtMode.menu &&
          ![..._modalOverlays, ovIntro].any(overlays.isActive);
    }
    return (_inAction || state == GameState.tutorial) &&
        gameOverCountdown == null;
  }

  void _petAlvie() {
    _alvieBounce = 1;
    if (_inRun) alviePetsThisRun += 1;
    if (_inRun && alviePetsThisRun == Tuning.alvieEndingPets - 3) {
      banter.say(
        BanterLine(
          Speaker.alvie,
          'Keep petting. I am drafting a business plan.',
          patience: 5,
        ),
      );
    }
    sound.play(Sfx.alvieMeow, rate: rand(0.9, 1.25));
    haptics.tap();
    _alviePets = realTime - _lastAlviePet < 0.7 ? _alviePets + 1 : 1;
    if (_alviePets == 1) alvieSay(AlvieMoment.petted);
    _lastAlviePet = realTime;
    final r = _alvieRect;
    popups.add(
      _obtainPopup(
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
      news: true,
    );
  }

  /// A banner in-game, or a toast on the title screen (where banners would hide behind the menu).
  /// Announcements play one after another instead of stacking.
  final List<(String, String)> _announceQueue = [];
  double _announceBusy = 0;

  /// High Noon is the best quiet in the game: nothing non-essential talks
  /// during it, or for a beat after it ends.
  double _quietUntil = 0;
  bool get _quiet => isHighNoon || realTime < _quietUntil;

  void _updateAnnouncements(double dt) {
    if (_announceBusy > 0) _announceBusy -= dt;
    if (_quiet) return;
    if (_announceBusy <= 0 &&
        _intercomTimer <= 0 &&
        _announceQueue.isNotEmpty) {
      final (t, sub) = _announceQueue.removeAt(0);
      _announce(t, sub);
    }
  }

  /// Unlocks and achievements found mid-run. They never interrupt play:
  /// they're held and told in one line when the wave is over (and in the
  /// first shift, only back on the menu).
  final List<(String, String)> _news = [];

  /// Shows held news as one banner (or a menu toast): the first item,
  /// and a count of the rest.
  void _tellNews() {
    if (_news.isEmpty) return;
    final (title, sub) = _news.first;
    final more = _news.length - 1;
    _news.clear();
    _announce(title, more == 0 ? sub : '+$more more in the Handbook');
  }

  void _announce(String title, String subtitle, {bool news = false}) {
    if (news && (_inRun || state == GameState.gameOver)) {
      _news.add((title, subtitle));
      return;
    }
    if (state == GameState.title) {
      toast.value = '$title\n$subtitle';
      _toastTimer = 3;
    } else if (_announceBusy > 0 || _intercomTimer > 0 || _quiet) {
      final entry = (title, subtitle);
      if (!_announceQueue.contains(entry)) {
        if (_announceQueue.length >= 8) _announceQueue.removeAt(0);
        _announceQueue.add(entry);
      }
    } else {
      _announceBusy = 2.3;
      banners.add(
        GameBanner(
          title,
          subtitle: subtitle,
          size: 24,
          color: const Color(0xFFFFCC4D),
          duration: 2,
          yFraction: linda.visible ? 0.4 : 0.62, // keep Linda's bubble clear
        ),
      );
    }
  }

  void _earn(Badge badge, {bool announce = true}) {
    if (!data.unlockBadge(badge)) return;
    badgesThisRun.add(badge);
    sound.play(Sfx.alvieMeow);
    if (announce) {
      _announce(
        'BADGE: ${badge.title.toUpperCase()}',
        badge.requirement,
        news: true,
      );
      popups.add(
        _obtainPopup(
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

  /// White hit-flash strength (softer with Reduced Flashing on).
  double get _hitFlash => data.reducedFlashing ? 0.3 : 1;

  /// A target's white hit-flash may start at most once per
  /// [Tuning.minScreenFlashGap]: a fast weapon on a big target (the
  /// Spatula on the Angry Customer) would otherwise strobe a large area.
  void _flashTarget(Target t) {
    if (realTime - t.lastFlashAt < Tuning.minScreenFlashGap) return;
    t.lastFlashAt = realTime;
    t.flash = _hitFlash;
  }

  double _lastClangAt = -100;

  /// Full-screen flashes (the red hurt vignette, the white boss-kill
  /// flash) may rise at most once per [Tuning.minScreenFlashGap]: a burst
  /// of hits keeps the vignette up instead of pulsing it, so the screen
  /// never flashes more than 3 times a second (PHOTOSENSITIVITY.md).
  double _lastRedRise = -10, _lastWhiteRise = -10;
  void _redFlash(double amount) {
    if (amount <= vignette) return;
    if (realTime - _lastRedRise < Tuning.minScreenFlashGap) {
      _redHold = realTime + Tuning.minScreenFlashGap;
      return;
    }
    _lastRedRise = realTime;
    vignette = amount;
  }

  void _whiteFlash(double amount) {
    if (realTime - _lastWhiteRise < Tuning.minScreenFlashGap) return;
    _lastWhiteRise = realTime;
    flashWhite = math.max(flashWhite, amount);
  }

  /// While hits keep coming, the vignette holds instead of fading and
  /// rising again.
  double _redHold = -10;

  Color _neon() => _neonColors[_rng.nextInt(_neonColors.length)];

  /// Light: revolver and boss hits.
  void _shakeLight([double amount = 4]) =>
      _trauma = math.max(_trauma, (amount / 18).clamp(0.0, 1.0));

  /// Heavy: salad and ice cream disasters.
  void _shakeHeavy() => _trauma = 1;

  /// Rhythmic: shaking a clogged bottle.
  void _shakeRhythmic() => _rhythm = 0.3;

  void _updateShake(double dt) {
    _trauma = math.max(0, _trauma - dt * 2.5); // decaying
    final a = _trauma * 18 * data.screenShakeScale;
    // Continuous oscillation instead of independent random jumps per frame.
    // Preserve the existing amplitude envelope and screen-shake setting.
    var dx =
        a *
        (0.65 * math.sin(realTime * 83) +
            0.35 * math.sin(realTime * 137 + 0.7));
    final dy =
        a *
        (0.7 * math.sin(realTime * 71 + 1.2) + 0.3 * math.sin(realTime * 113));
    if (_rhythm > 0) {
      _rhythm = math.max(0, _rhythm - dt);
      dx +=
          math.sin(realTime * 45) * 7 * (_rhythm / 0.3) * data.screenShakeScale;
    }
    _shakeOffset = Offset(dx, dy);
  }

  // Conservative padding keeps rotated sprites and camera shake visible.
  bool _effectVisible(double x, double y, double extent) {
    final margin = extent + 80;
    return x >= -margin &&
        x <= size.x + margin &&
        y >= -margin &&
        y <= size.y + margin;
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
    final scaledCount =
        (count *
                const [0.45, 0.7, 1.0][_effectsTier] *
                (_busyScreen ? Tuning.busyParticles : 1))
            .ceil();
    final available = math.min(
      scaledCount,
      math.max(0, _debrisBudget - debris.length),
    );
    if (available == 0) return;
    final img = art[asset];
    for (var i = 0; i < available; i++) {
      debris.add(
        _obtainDebris(
          img,
          at.dx,
          at.dy,
          width * rand(0.7, 1.2),
          tint: tint,
          speedMin: sMin,
          speedMax: sMax,
        )..weigh(_debrisWeight(asset, tint)),
      );
    }
  }

  /// Different bits fall differently: lettuce drifts, cheese flops, pickles
  /// and crumbs drop, wood tumbles, metal falls hard. Small random variety.
  double _debrisWeight(String asset, Color? tint) {
    final base = switch (asset) {
      'flying_lettuce' => 0.5,
      'flying_cheese' => 0.75,
      'soft_dot' => 0.8,
      'fx_twig' => 1.15,
      'fx_foil' => tint != null ? 1.6 : 0.6, // tinted = rusty metal
      'fx_casing' => 1.4,
      _ => 1.0,
    };
    return base * rand(0.9, 1.1);
  }

  void _splat(
    String asset,
    Offset at,
    double scale, {
    Color? tint,
    bool additive = false,
  }) {
    if (scale <= 0) return;
    if (splats.length >= 64) _recycleSplat(splats.removeAt(0));
    final width = size.x * 0.2 * scale;
    final splat = _splatPool.isEmpty
        ? Splat(art[asset], at.dx, at.dy, width, tint: tint, additive: additive)
        : (_splatPool.removeLast()..reset(
            art[asset],
            at.dx,
            at.dy,
            width,
            tint: tint,
            additive: additive,
          ));
    splats.add(splat);
    if (additive) return; // neon fever splats don't stain
    // Above the horizon there is only sky behind the burger: nothing to stain.
    if (at.dy < horizonY) return;
    // The sauce also hits the road behind: it slides down and fades.
    stains.add(
      Stain(
        art[asset],
        at.dx + rand(-12, 12),
        at.dy + rand(-8, 8),
        size.x * 0.11 * scale,
        asset == 'splat_mustard'
            ? const Color(0xFFE6B40D)
            : const Color(0xFFA80D0A),
      ),
    );
    if (stains.length > 30) stains.removeAt(0);
  }

  void _explode(TargetKind kind, Offset p, {double intensity = 1}) {
    final w = size.x;
    int n(int c) => math.max(1, (c * intensity).round());
    const crumb = Color(0xFFE09A4D);
    switch (kind) {
      case TargetKind.classic:
      case TargetKind.miniSlider:
      case TargetKind.ninetyNine:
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
      case TargetKind.sliderBox:
      case TargetKind.customer:
        break;
    }
  }

  // ------------------------------------------------------------------
  // Rendering
  // ------------------------------------------------------------------

  double get _hudTop => math.max(safeArea.top, 20) + 6;
  Offset get _pauseCenter => Offset(size.x - safeArea.right - 36, _hudTop + 20);

  @override
  /// The canvas is clear where nothing is drawn: the title painting shows
  /// through it on the menu (lib/ui/key_art_stage.dart).
  @override
  Color backgroundColor() => const Color(0x00000000);

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (!art.isLoaded) return;
    if (_paintingOnly) {
      // The menu: the painting is the scene. Only the animated Alvie
      // (when the painted one is out of view) and his pets are drawn.
      // He strolls in once the opening is over (during it the camera
      // passes the painted Alvie, and there is only ever one).
      if (_paintedAlvie == null && _menuAlvieIn > 0) {
        final fade = _menuAlvieIn < 1;
        if (fade) {
          canvas.saveLayer(
            null,
            Paint()..color = Color.fromRGBO(0, 0, 0, _menuAlvieIn),
          );
        }
        _drawSidekicks(canvas, withPony: false);
        if (fade) canvas.restore();
      }
      for (final p in popups) {
        p.render(canvas);
      }
      _drawAlvieBubble(canvas);
      return;
    }
    if (_sceneFade < 1) {
      // Wave 1 fading in over the painting.
      canvas.saveLayer(
        null,
        Paint()..color = Color.fromRGBO(0, 0, 0, _sceneFade.clamp(0.0, 1.0)),
      );
      _renderScene(canvas);
      canvas.restore();
      return;
    }
    _renderScene(canvas);
  }

  void _renderScene(Canvas canvas) {
    final w = size.x, h = size.y;
    final full = Rect.fromLTWH(0, 0, w, h);

    canvas.save();
    canvas.translate(_shakeOffset.dx, _shakeOffset.dy - deathPan);
    if (_killCam > 0) {
      // Ease in fast, hold, ease back out.
      final t = 1 - _killCam / _killCamLength;
      final z = t < 0.15
          ? t / 0.15
          : (t > 0.75 ? (1 - (t - 0.75) / 0.25) : 1.0);
      // Motion-sensitive players: the punch-in follows the Screen Shake setting.
      final zoom =
          1 +
          0.28 *
              data.screenShakeScale *
              Curves.easeInOutCubic.transform(z.clamp(0.0, 1.0));
      canvas.translate(_killCamAt.dx, _killCamAt.dy);
      canvas.scale(zoom);
      canvas.translate(-_killCamAt.dx, -_killCamAt.dy);
    }
    // "Watch this": a small lean toward the saucer (see [_storyFocus]).
    final storyZoom = _storyZoom;
    if (storyZoom != 1) {
      canvas.translate(_storyFocusAt.dx, _storyFocusAt.dy);
      canvas.scale(storyZoom);
      canvas.translate(-_storyFocusAt.dx, -_storyFocusAt.dy);
    }

    // Depth: the painting leans a little toward your aim and the sky half
    // as much (Reduced Motion keeps it all but still).
    final lean = _parallax * MotionPrefs.scale * Tuning.parallaxPx;
    final grow = _bgRect.width > 0
        ? (_bgRect.width + Tuning.parallaxPx * 2) / _bgRect.width
        : 1.0;
    Rect layer(double depth) => Rect.fromCenter(
      center: _bgRect.center - Offset(lean * depth, 0),
      width: _bgRect.width * grow,
      height: _bgRect.height * grow,
    );
    final scene = layer(1);
    _drawImage(canvas, art[_backdropFor(propField.location)], scene);
    if (_bgFade > 0.01 && _prevBackdrop != null) {
      final prev = art[_prevBackdrop!];
      _drawImage(
        canvas,
        prev,
        _coverRect(prev, scene),
        opacity: easeInOutCubic(_bgFade),
      );
    }
    if (feverBg < 0.3 && _bgFade < 0.5) {
      ambience.renderSky(
        canvas,
        layer(0.5),
        (n) => art.hasCustom(n) ? art[n] : null,
      );
      ambience.renderScene(canvas, scene);
    }
    if (feverBg > 0.01) {
      final fever = art['bg_fever'];
      _drawImage(canvas, fever, _coverRect(fever, scene), opacity: feverBg);
    }
    // Busy backdrops sit back a little so burgers read against them. Only
    // the painting dims: targets, Patty and the HUD stay at full strength.
    final dim = math.min(
      0.5,
      math.max(
            afterHours
                ? Tuning.afterHoursDim
                : Tuning.backdropDim(propField.location),
            feverBg * Tuning.feverBackdropDim,
          ) +
          (data.highVisibility ? Tuning.highVisibilityDim : 0) +
          // Late waves: the painting steps back a little further so the
          // burgers and salads read at a glance.
          (_inRun && wave >= 7 ? Tuning.lateWaveDim : 0) +
          Tuning.busyDim * _calmScene,
    );
    if (dim > 0) {
      canvas.drawRect(_bgRect, Paint()..color = Color.fromRGBO(12, 6, 2, dim));
    }
    _drawSky(canvas);
    if (feverBg < 0.3 && _bgFade < 0.5) {
      ambience.renderLights(
        canvas,
        scene,
        reducedFlashing: data.reducedFlashing,
      );
    }
    _drawGroundLight(canvas);
    _drawLinda(canvas);
    _drawRare(canvas);
    _drawAliens(canvas);
    _drawAlienScene(canvas); // behind the props and everything you shoot
    Stain.glow = afterHours && feverBg < 0.5;
    Stain.glowSoft = _effectsTier > 0;
    for (final st in stains) {
      st.render(canvas);
    }
    Stain.glow = false;
    for (final sc in scraps) {
      sc.render(canvas);
    }
    // After hours the daytime props take on the night's colour.
    final nightProps = afterHours;
    if (nightProps) {
      canvas.saveLayer(
        null,
        Paint()
          ..colorFilter = const ColorFilter.mode(
            Color(0xFFB4B8E6),
            BlendMode.modulate,
          ),
      );
    }
    propField.render(
      canvas,
      time: realTime,
      image: (a) => art.hasCustom(a) ? art[a] : null,
      tumbleweed: art['hazard_tumbleweed'],
      reducedFlashing: data.reducedFlashing,
    );
    if (nightProps) canvas.restore();
    _drawVending(canvas); // in front of the scenery
    for (final r in rubble) {
      r.render(canvas, reducedFlashing: data.reducedFlashing);
    }

    final dot = art['soft_dot'];
    for (final d in dust) {
      if (d.near) continue;
      _drawImage(
        canvas,
        dot,
        Rect.fromCenter(
          center: Offset(d.x, d.y),
          width: d.size * 0.85,
          height: d.size * 0.85,
        ),
        opacity: d.alpha * 0.65 * _edgeWeight(d.x),
        // After hours the dust is fireflies.
        tint: afterHours ? const Color(0xFFC8FFB0) : const Color(0xFFF5D19E),
      );
    }

    final sorted = targets.toList()..sort((a, b) => a.z.compareTo(b.z));
    // Contact shadows for everything walking the road: they shrink and
    // fade as a burger hops, so you can read its height and landing.
    for (final t in sorted) {
      if (_effectsTier == 0) break; // low-power: skip the soft shadows
      if (t.dead || (t.motion != Motion.road && t.motion != Motion.patrol)) {
        continue;
      }
      final h = t.baseHeight * t.scale;
      final w = t.baseWidth * t.scale;
      final up = (t.poseLift / 16).clamp(0.0, 1.0);
      _contactShadow(
        canvas,
        Offset(t.x + t.swirlX + t.knock.value, t.y + t.poseLift + h * 0.46),
        w * (0.7 - 0.2 * up),
        a: (0.8 - 0.4 * up) * (w / 90).clamp(0.55, 1.0),
      );
    }
    // Readability: every target gets a halo, stronger on busy backdrops
    // (a light one on the Fever Dream's purple sky).
    Target.halo = isFever
        ? 0.8
        : switch (propField.location) {
            Location.fastFoodRestaurant => 0.45,
            Location.gasStation => 0.7,
            Location.countyFair => 1.0,
            // Busy interiors (shelves, a lobby) get the fair's halo.
            Location.grocery || Location.corporate => 0.9,
            Location.motel ||
            Location.area57 ||
            Location.factory ||
            Location.mothership => 0.7,
          };
    Target.haloColor = isFever
        ? const Color(0xFFFFF4D6)
        : const Color(0xFF1A0E06);
    Target.haloSoft = _effectsTier > 0;
    // A light sticker rim that strengthens as the light drops; bold for
    // High Visibility. Burgers warm, salads green: never confused.
    final hv = data.highVisibility;
    Target.rim = hv
        ? 1.0
        : (isFever
              ? 0.3
              : Tuning.targetRim(
                  wave: wave,
                  afterHours: afterHours,
                  night: nightShift,
                ));
    Target.rimWidth = hv ? 2.6 : (afterHours ? 1.8 : 1.4);
    Target.rimColor = afterHours
        ? const Color(0xFFFFD36B)
        : const Color(0xFFFFF1CF);
    Target.rimSaladColor = const Color(0xFF8DFF7A);
    _drawScanner(canvas); // under the burgers it scans
    for (final t in sorted) {
      t.render(canvas, art[t.asset]);
    }
    Target.halo = 0; // title screen, previews and the rest stay as drawn
    Target.rim = 0;

    _drawSidekicks(canvas);
    _drawPatty(canvas);
    _drawTheSalad(canvas); // its spotlight dims everyone, Patty included
    _drawAlvieBubble(canvas); // on top of Patty
    _drawPattyBubble(canvas);
    _drawPostcard(canvas);

    for (final d in dust) {
      if (!d.near) continue;
      _drawImage(
        canvas,
        dot,
        Rect.fromCenter(
          center: Offset(d.x, d.y),
          width: d.size,
          height: d.size,
        ),
        opacity: d.alpha * _edgeWeight(d.x),
        tint: const Color(0xFFF5D19E),
      );
    }
    for (final s in splats) {
      final extent = s.size * math.max(1.0, s.image.height / s.image.width);
      if (_effectVisible(s.x, s.y, extent)) s.render(canvas);
    }
    for (final d in debris) {
      final extent = d.size * math.max(1.0, d.image.height / d.image.width);
      if (_effectVisible(d.x, d.y, extent)) d.render(canvas);
    }
    for (final t in tracers) {
      t.render(canvas);
    }
    for (final f in flashes) {
      if (_effectVisible(f.at.dx, f.at.dy, f.size * 1.5)) f.render(canvas);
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
      // A slow breath of fire (under 1 a second), never a strobe: this
      // border covers a big share of the screen (see PHOTOSENSITIVITY.md).
      final flicker = data.reducedFlashing
          ? 0.85
          : 0.8 + 0.2 * math.sin(realTime * 4);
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
    if (supersized && state != GameState.title) {
      final pulse = data.reducedFlashing
          ? 0.55
          : 0.55 + 0.25 * math.sin(realTime * 6);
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
    if (flashWhite > 0.01) {
      canvas.drawRect(
        full,
        Paint()
          ..color = Color.fromRGBO(255, 250, 235, flashWhite.clamp(0.0, 1.0)),
      );
    }
    // Cinematic letterbox bars
    if (letterbox > 0.01 && !_inAction && !isHighNoon) {
      final bar = (math.max(56, h * 0.1) + safeArea.top) * letterbox;
      final bottomBar = (math.max(56, h * 0.1) + safeArea.bottom) * letterbox;
      final black = Paint()..color = const Color(0xFF000000);
      canvas.drawRect(Rect.fromLTWH(0, 0, w, bar), black);
      canvas.drawRect(Rect.fromLTWH(0, h - bottomBar, w, bottomBar), black);
      if (isHighNoon && letterbox > 0.6) {
        GameText.draw(
          canvas,
          'HIGH NOON  ·  2X',
          Offset(w / 2, h - bottomBar / 2),
          size: 13,
          font: GameText.deadpan,
          color: Color.fromRGBO(255, 204, 77, (letterbox - 0.6) / 0.4),
        );
      }
    }

    _drawRanch(canvas);

    if (state != GameState.title && state != GameState.boot) {
      // The HUD steps back while the story has the floor.
      final soft = Tuning.storyFocusHud * _storyFocus;
      if (soft > 0.01) {
        canvas.saveLayer(
          null,
          Paint()..color = Color.fromRGBO(0, 0, 0, 1 - soft),
        );
        _drawHud(canvas);
        canvas.restore();
      } else {
        _drawHud(canvas);
      }
    }
    if (showPerf) _drawPerf(canvas);
    for (final b in banners) {
      b.render(canvas, screen, see: _seeThrough(b.area(screen)));
    }
  }

  /// [img] scaled to fill [frame] without stretching (centered, cropping
  /// what overflows). Paintings of other shapes than the location's own
  /// (the Fever Dream, the one fading out) keep their proportions.
  Rect _coverRect(ui.Image img, Rect frame) {
    final s = math.max(frame.width / img.width, frame.height / img.height);
    return Rect.fromCenter(
      center: frame.center,
      width: img.width * s,
      height: img.height * s,
    );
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
      ..filterQuality = _effectsTier == 0
          ? FilterQuality.low
          : FilterQuality.medium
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
  void _drawSky(Canvas canvas) {
    final full = Rect.fromLTWH(0, 0, size.x, size.y);
    final calm = 1 - feverBg; // FEVER-DREAM overrides the time of day
    if (_skyBright > 0.01 && calm > 0.01) {
      canvas.drawRect(
        full,
        Paint()
          ..color = Color.fromRGBO(255, 244, 214, _skyBright * calm)
          ..blendMode = BlendMode.screen,
      );
    }
    if ((_skyR < 0.99 || _skyG < 0.99 || _skyB < 0.99) && calm > 0.01) {
      canvas.drawRect(
        full,
        Paint()
          ..color = Color.fromRGBO(
            (255 * (1 - (1 - _skyR) * calm)).round(),
            (255 * (1 - (1 - _skyG) * calm)).round(),
            (255 * (1 - (1 - _skyB) * calm)).round(),
            1,
          )
          ..blendMode = BlendMode.multiply,
      );
    }
    if (_skyNight > 0.01 && calm > 0.01) _drawNight(canvas, _skyNight * calm);
  }

  /// Alvie owns the franchise (secret ending): a tiny golden crown on his hat.
  /// Alvie, with his tail and ears drawn as their own layers so they can
  /// move independently. Falls back to the single sprite.
  void _drawAlvieLayers(Canvas canvas, String faceName, Rect box) {
    if (!_alvieLayered) {
      _drawImage(canvas, art[faceName], box);
      return;
    }
    // The same face (blink, unimpressed) with the tail and ears painted out.
    final bodyName = faceName.replaceFirst(
      'sidekick_alvie',
      'sidekick_alvie_body',
    );
    final body =
        art[art.hasCustom(bodyName) ? bodyName : 'sidekick_alvie_body'];
    _drawImage(canvas, body, box);
    final src = art['sidekick_alvie'];
    Offset at((double, double) px) => Offset(
      box.left + box.width * px.$1 / src.width,
      box.top + box.height * px.$2 / src.height,
    );
    void part(String name, (double, double) pivot, double angle) {
      final p = at(pivot);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(angle);
      canvas.translate(-p.dx, -p.dy);
      _drawImage(canvas, art[name], box);
      canvas.restore();
    }

    part('sidekick_alvie_tail', Tuning.alvieTailPivot, _alvieParts.tail);
    // Outward is anticlockwise for the left ear, clockwise for the right.
    part(
      'sidekick_alvie_ear_left',
      Tuning.alvieEarLeftPivot,
      -_alvieParts.leftEar,
    );
    part(
      'sidekick_alvie_ear_right',
      Tuning.alvieEarRightPivot,
      _alvieParts.rightEar,
    );
    _drawImage(canvas, art['sidekick_alvie_brim'], box);
  }

  void _drawAlvieCrown(Canvas canvas, double aw, double ah) {
    final cx = -aw / 2 + aw * Tuning.alvieCrownX;
    final base = -ah + ah * Tuning.alvieCrownY;
    final cw = aw * 0.15, ch = aw * 0.10;
    final crown = Path()
      ..moveTo(cx - cw / 2, base)
      ..lineTo(cx - cw / 2, base - ch * 0.55)
      ..lineTo(cx - cw * 0.25, base - ch * 0.25)
      ..lineTo(cx, base - ch)
      ..lineTo(cx + cw * 0.25, base - ch * 0.25)
      ..lineTo(cx + cw / 2, base - ch * 0.55)
      ..lineTo(cx + cw / 2, base)
      ..close();
    canvas.drawPath(
      crown,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(cx, base - ch),
          Offset(cx, base),
          const [Color(0xFFFFF0A0), Color(0xFFE6B23A), Color(0xFF9A6A12)],
          const [0, 0.5, 1],
        ),
    );
    canvas.drawPath(
      crown,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFF6A4608),
    );
    canvas.drawCircle(
      Offset(cx, base - ch * 0.3),
      cw * 0.08,
      Paint()..color = const Color(0xFFD8203A),
    );
    // A little sparkle now and then.
    final t = (realTime % 3.1) / 3.1;
    if (t < 0.15) {
      final a = 1 - (t / 0.15 - 0.5).abs() * 2;
      final sp = Paint()
        ..color = Color.fromRGBO(255, 255, 255, a)
        ..strokeWidth = 1.5;
      final c = Offset(cx + cw * 0.3, base - ch * 0.9);
      canvas.drawLine(c - const Offset(5, 0), c + const Offset(5, 0), sp);
      canvas.drawLine(c - const Offset(0, 5), c + const Offset(0, 5), sp);
    }
  }

  void _drawNight(Canvas canvas, double amount) {
    final w = size.x, h = size.y;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        // Moonlight, not a blackout: the road stays readable.
        ..color = Color.fromRGBO(138, 150, 212, amount)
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
    // The wooden DRIVE-THRU sign glows neon after dark.
    if (propField.location == Location.fastFoodRestaurant &&
        art.hasCustom('bg_desert_sunset')) {
      final sign = Rect.fromLTRB(
        _bgRect.left + _bgRect.width * 0.665,
        _bgRect.top + _bgRect.height * 0.575,
        _bgRect.left + _bgRect.width * 0.975,
        _bgRect.top + _bgRect.height * 0.648,
      );
      // A dying-neon stutter now and then (under 1.5 a second).
      final flicker = (!data.reducedFlashing && math.sin(realTime * 9) > 0.96)
          ? 0.35
          : 1.0;
      final neon = RRect.fromRectAndRadius(sign, const Radius.circular(10));
      canvas.drawRRect(
        neon,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..color = Color.fromRGBO(255, 50, 170, 0.55 * amount * flicker)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
      canvas.drawRRect(
        neon,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = Color.fromRGBO(255, 170, 230, 0.95 * amount * flicker),
      );
    }
  }

  void _drawSidekicks(Canvas canvas, {bool withPony = true}) {
    final w = size.x;
    final feet = size.y - safeArea.bottom - 4;
    // Alvie rocks in his chair, bottom-left.
    final scared = state == GameState.boss;
    final asleep = _inRun && !scared && !isFever && realTime - lastShotTime > 6;
    final alvieFace = _alvieFace(asleep: asleep && !alvieCool);
    final alvie = art[alvieFace];
    final aw = math.min(w * 0.26, 140.0);
    final ah = aw * alvie.height / alvie.width;
    final m = MotionPrefs.scale;
    _contactShadow(canvas, Offset(aw * 0.45, feet - 2), aw * 0.8);
    canvas.save();
    canvas.translate(aw * 0.45 + (scared ? rand(-1.6, 1.6) * m : 0), feet);
    // The rocking chair, plus a lean toward the action (or away, startled).
    final startle = _alvieStartle.value; // negative = up
    canvas.rotate(
      (_alvieRock(asleep) * (asleep ? 0.04 : 0.087) - _alvieBounce * 0.12) * m +
          _alvieLook * 0.035 * m +
          startle * 0.004,
    );
    final hop = math.sin(_alvieBounce * math.pi) * 10;
    canvas.translate(0, -hop + math.min(0, startle));
    // Breathing: slow and deep asleep, quicker awake; anchored at her feet.
    final breathe =
        (math.sin(realTime * (asleep ? 1.4 : 2.4)) * 0.8 +
            math.sin(realTime * (asleep ? 0.5 : 0.9) + 0.7) * 0.2) *
        (asleep ? 0.018 : 0.01) *
        m;
    // A post-wave stretch: up tall, then back down (eased both ways).
    final st = _alvieStretch > 0
        ? math.sin((1 - _alvieStretch / 1.6) * math.pi) * 0.06 * m
        : 0.0;
    final sy = 1 + breathe + st - _alvieBounce * 0.05;
    canvas.scale(1 + _alvieBounce * 0.05 - st * 0.4 - breathe * 0.4, sy);
    _drawAlvieLayers(canvas, alvieFace, Rect.fromLTWH(-aw / 2, -ah, aw, ah));
    if (wave >= 8 && state != GameState.title) {
      // Alvie has defected: a tiny gold MANAGER badge, glinting.
      final badgeAt = Offset(-aw / 2 + aw * 0.42, -ah + ah * 0.42);
      canvas.drawCircle(
        badgeAt,
        aw * 0.065,
        Paint()..color = const Color(0xFFE6B23A),
      );
      canvas.drawCircle(
        badgeAt,
        aw * 0.065,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFF7A5210),
      );
      final glint = (realTime % 2.2) / 2.2;
      if (glint < 0.25) {
        final gx = badgeAt.dx - aw * 0.06 + aw * 0.12 * (glint / 0.25);
        canvas.drawLine(
          Offset(gx, badgeAt.dy - aw * 0.05),
          Offset(gx + 3, badgeAt.dy + aw * 0.05),
          Paint()
            ..color = const Color(0xE6FFFFFF)
            ..strokeWidth = 2,
        );
      }
    }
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
    if (data.alvieCrowned) _drawAlvieCrown(canvas, aw, ah);
    canvas.restore();
    if (!withPony) return;
    // The pony waits patiently with the order, bottom-right.
    final pony = art['mount_pony'];
    final pw = math.min(w * 0.36, 200.0);
    _contactShadow(canvas, Offset(w - pw * 0.4, feet - 2), pw * 0.7);
    final ph = pw * pony.height / pony.width;
    // A slow, uneven breath (volume-preserving, under 1%) and an occasional
    // shift of weight from hoof to hoof, pivoting on the hooves.
    final breath =
        (math.sin(realTime * 1.7) * 0.7 + math.sin(realTime * 0.63 + 2) * 0.3) *
        0.008 *
        m;
    final shift = math.sin(realTime * 0.31 + 1.1);
    final lean =
        (shift.abs() > 0.8 ? shift.sign * (shift.abs() - 0.8) * 5 : 0.0) *
        0.012 *
        m;
    final hooves = Offset(w - pw * 0.88 + pw / 2, feet + 2);
    canvas.save();
    canvas.translate(hooves.dx, hooves.dy);
    canvas.rotate(lean);
    canvas.scale(1 - breath * 0.5, 1 + breath);
    _drawImage(canvas, pony, Rect.fromLTWH(-pw / 2, -ph, pw, ph));
    canvas.restore();
  }

  /// Run one's salad, made unmistakable with pictures only: while the world
  /// is in slow motion everything else dims under a spotlight, and the salad
  /// itself is visibly rotten (stink lines, a cloud of flies, a drip).
  void _drawTheSalad(Canvas canvas) {
    Target? s;
    for (final t in targets) {
      if (t.theSalad && !t.dead) s = t;
    }
    if (s == null) return;
    final c = Offset(s.x + s.swirlX, s.y + s.swirlY);
    final r = s.baseWidth * s.scale * 0.5;
    // Spotlight: the rest of the screen drops into shadow during the beat.
    final spot = (_breathT / 0.6).clamp(0.0, 1.0);
    if (spot > 0.01) {
      final screen = Offset.zero & Size(size.x, size.y);
      canvas.drawRect(
        screen,
        Paint()
          ..shader = ui.Gradient.radial(
            c,
            r * 4,
            [
              const Color(0x00000000),
              const Color(0x00000000),
              Color.fromRGBO(0, 0, 0, 0.7 * spot),
            ],
            [0, 0.38, 1],
          ),
      );
      // Redraw it on top so the dimming never touches the salad.
      s.render(canvas, art[s.asset]);
    }
    final m = MotionPrefs.scale;
    // Stink lines: wavy, sickly green, rising off it.
    final stink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      final k = ((realTime * 0.6 + i / 3) % 1);
      final x0 = c.dx + (i - 1) * r * 0.55;
      final path = Path()..moveTo(x0, c.dy - r * 0.6);
      for (var j = 1; j <= 6; j++) {
        final y = c.dy - r * 0.6 - j * r * 0.16 - k * r * 0.5;
        path.lineTo(
          x0 + math.sin(j * 1.4 + realTime * 4 + i) * 7 * (0.4 + m),
          y,
        );
      }
      stink.color = Color.fromRGBO(120, 150, 40, 0.75 * (1 - k));
      canvas.drawPath(path, stink);
    }
    // Flies: little dark buzzing dots with blurry wings.
    final fly = Paint()..color = const Color(0xE6151515);
    final wing = Paint()..color = const Color(0x99E8F0FF);
    for (var i = 0; i < 7; i++) {
      final a = realTime * (3.1 + i * 0.7) + i * 1.7;
      final p =
          c +
          Offset(
            math.cos(a) * r * (0.75 + 0.2 * math.sin(realTime * 7 + i)),
            -r * 0.35 + math.sin(a * 1.3) * r * 0.45,
          );
      canvas.drawCircle(p, 4.5, fly);
      final flap = math.sin(realTime * 60 + i).abs() * 3 + 1;
      canvas.drawOval(
        Rect.fromCenter(
          center: p + const Offset(-2, -3),
          width: 5,
          height: flap,
        ),
        wing,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: p + const Offset(2, -3),
          width: 5,
          height: flap,
        ),
        wing,
      );
    }
    // A slow, gross drip of dressing off the bottom.
    final d = (realTime * 0.8) % 1;
    canvas.drawCircle(
      Offset(c.dx + r * 0.2, c.dy + r * 0.45 + d * r * 0.6),
      4 * (1 - d * 0.5),
      Paint()..color = Color.fromRGBO(205, 210, 150, 0.85 * (1 - d)),
    );
  }

  /// A soft contact shadow so characters sit on the ground.
  /// Light on the ground: gunfire, and after hours the glowing burgers and
  /// salads tint the road under them. Under the targets, never over them.
  void _drawGroundLight(Canvas canvas) {
    lights.render(canvas, reducedFlashing: data.reducedFlashing);
    if (!afterHours || _effectsTier == 0 || feverBg > 0.5) return;
    for (final t in targets) {
      if (t.dead) continue;
      final salad = t.lookAsset == 'glow_salad';
      if (!salad && t.lookAsset != 'glow_burger') continue;
      final w = t.baseWidth * t.scale;
      final h = t.baseHeight * t.scale;
      LightPool.glow(
        canvas,
        Offset(t.x + t.swirlX, t.y + h * 0.5),
        w * 0.85,
        salad ? const Color(0xFF7DFF6A) : const Color(0xFFFFC24A),
        0.16,
        squash: 0.32,
      );
    }
  }

  void _contactShadow(Canvas canvas, Offset at, double width, {double a = 1}) {
    if (width <= 0 || a <= 0) return;
    final warmth = ((1 - _skyB) * (1 - feverBg)).clamp(0.0, 1.0);
    final night = (_skyNight * (1 - feverBg)).clamp(0.0, 1.0);
    final opacity = (a * (1 - night * 0.3)).clamp(0.0, 1.0);
    // A broad, soft penumbra plus a compact core directly beneath the feet.
    // The core stays anchored even as the warm evening shadow lengthens.
    canvas.drawOval(
      Rect.fromCenter(
        center: at + Offset(width * warmth * 0.12, 0),
        width: width * (1 + warmth * 0.35),
        height: width * (0.16 + warmth * 0.035),
      ),
      Paint()
        ..color = Color.fromRGBO(30, 14, 4, 0.20 * opacity)
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          (width * 0.045).clamp(1.5, 6.0).toDouble(),
        ),
    );
    canvas.drawOval(
      Rect.fromCenter(center: at, width: width * 0.72, height: width * 0.085),
      Paint()
        ..color = Color.fromRGBO(24, 12, 5, 0.13 * opacity)
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          (width * 0.018).clamp(0.8, 2.5).toDouble(),
        ),
    );
  }

  void _drawPatty(Canvas canvas) {
    final outfit = data.equippedOutfit;
    String assetFor(String pose) {
      final outfitArt = '${pose}_${outfit.id}';
      return outfit != Outfit.classic && art.hasCustom(outfitArt)
          ? outfitArt
          : pose;
    }

    final idleName = assetFor('patty_idle');
    final shootName = assetFor('patty_shoot');
    final dressed = idleName != 'patty_idle';
    final blinking =
        !dressed &&
        shootPose <= 0 &&
        _poseBlend < 0.1 &&
        !clogged &&
        frozen <= 0 &&
        _pattyBlink.closed &&
        art.hasCustom('patty_idle_blink');
    final idle = art[blinking ? 'patty_idle_blink' : idleName];
    final shoot = art[shootName];
    final pw = pattyWidth;
    final ph = _pattyHeight;
    final feet = _pattyFeet;
    final down = gameOverCountdown != null || state == GameState.gameOver;
    var dx = size.x / 2;
    if (clogged) {
      // She's furiously shaking the bottle (calmer with Reduced Motion).
      dx += math.sin(realTime * 60) * 3 * MotionPrefs.scale;
    }
    if (!down) _contactShadow(canvas, Offset(dx, feet - 2), pw * 0.62);
    canvas.save();
    canvas.translate(dx, feet);
    if (down) {
      // She topples like a body, not a rotating sign: slow to start,
      // accelerating as she goes, a small bounce on landing, then still.
      final t = state == GameState.gameOver
          ? 1.0
          : ((1 - (gameOverCountdown! / 1.8)) * 1.6).clamp(0.0, 1.0);
      const fallEnd = 0.72;
      final double fall;
      if (t < fallEnd) {
        final k = t / fallEnd;
        fall = k * k; // gravity: accelerates into the ground
      } else {
        final k = (t - fallEnd) / (1 - fallEnd);
        fall = 1 - 0.06 * math.sin(k * math.pi) * (1 - k) * MotionPrefs.scale;
      }
      canvas.rotate(-math.pi / 2 * 0.95 * fall);
    }
    canvas.rotate(_aim); // snaps slightly toward the tap
    // Recoil: the shoulders kick back and down from the chest, then settle.
    final kick = _pattyKick.value;
    final chestY = -ph * 0.62;
    canvas.translate(0, chestY);
    canvas.rotate(-0.0035 * kick * (_aim >= 0 ? 1 : -1));
    canvas.translate(0, -chestY + kick * 0.7);
    // Breathing: a slow, slight rise of the chest, anchored at the boots so
    // her feet never slide. Paused while she's aiming.
    // Two unrelated rhythms so it never reads as a metronome, plus a slow
    // weight shift from boot to boot.
    final breathe =
        (math.sin(realTime * 2.1 + 0.22 * math.sin(realTime * 0.43)) * 0.85 +
            math.sin(realTime * 4.2 + 0.4) * 0.15) *
        0.006 *
        MotionPrefs.scale *
        (1 - _poseBlend);
    // Ease into a held stance, rather than continuously rocking like a pendulum.
    // The pivot stays at the boots; no horizontal translation or hitbox change.
    final stancePhase = math.sin(
      realTime * 0.37 + 0.4 + 0.2 * math.sin(realTime * 0.11),
    );
    final stance = stancePhase * (1.5 - 0.5 * stancePhase * stancePhase);
    final recoilStillness = 1 - (kick.abs() / 12).clamp(0.0, 1.0);
    final idleWeight = down || clogged || frozen > 0
        ? 0.0
        : (1 - _poseBlend) * MotionPrefs.scale * recoilStillness;
    canvas.rotate(stance * 0.009 * idleWeight);
    canvas.scale(1 - breathe * 0.35, 1 + breathe);
    Rect rectFor(ui.Image img) => dressed
        // Outfit art keeps its own width (arms and guns spread wider).
        ? Rect.fromLTWH(
            -ph * img.width / img.height / 2,
            -ph,
            ph * img.width / img.height,
            ph,
          )
        : Rect.fromLTWH(-pw / 2, -ph, pw, ph);
    final tint = frozen > 0
        ? const Color(0xFFA6D9FF)
        : (dressed ? null : outfit.tint);
    // Both poses share the same feet anchor and height, so blending them
    // never jumps. The idle pose stays solid underneath to avoid ghosting.
    if (_poseBlend < 0.98) _drawImage(canvas, idle, rectFor(idle), tint: tint);
    if (_poseBlend > 0.02) {
      _drawImage(
        canvas,
        shoot,
        rectFor(shoot),
        tint: tint,
        opacity: _poseBlend < 0.98 ? _poseBlend : 1,
      );
    }
    final hat = dressed ? null : data.equippedHat; // outfits bring their own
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
    final hudWidth = math.max(0.0, w - safeArea.horizontal - 16);
    // Stable contrast across bright skies and busy scenery.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(safeArea.left + 8, top - 8, hudWidth, 108),
        const Radius.circular(12),
      ),
      Paint()..color = const Color(0x801A120A),
    );
    // Weathered wanted-board scoreboard: rattles and drops dust on damage / boss kills.
    final board = art['sign_score'];
    final rattle = _boardRattle > 0
        ? math.sin(realTime * 70) * 3 * _boardRattle * MotionPrefs.scale
        : 0.0;
    final srcH = board.height * 0.62;
    const boardW = 92.0;
    final boardH = boardW * srcH / board.width;
    canvas.save();
    canvas.translate(safeArea.left + 12 + rattle, top - 4);
    canvas.rotate(rattle * 0.01);
    canvas.drawImageRect(
      board,
      Rect.fromLTWH(0, 0, board.width.toDouble(), srcH),
      Rect.fromLTWH(0, 0, boardW, boardH),
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
    final scoreFont = math.min(
      32.0,
      math.max(
        12.0,
        (w - safeArea.horizontal - 180) / math.max(1, '$score'.length) * 1.35,
      ),
    );
    GameText.draw(
      canvas,
      '$score',
      Offset(safeArea.left + 12 + boardW + 8, top),
      size: scoreFont,
      anchor: TextAnchor.topLeft,
    );
    GameText.draw(
      canvas,
      'BEST ${math.max(data.highScore, score)}',
      Offset(safeArea.left + 12 + boardW + 10, top + 38),
      size: math.min(
        12.0,
        math.max(
          8.0,
          (w - safeArea.horizontal - 170) /
              ('BEST ${math.max(data.highScore, score)}'.length) *
              1.5,
        ),
      ),
      color: const Color(0xFFFFFFFF),
      anchor: TextAnchor.topLeft,
    );
    final hat = art['ui_cowboy_hat_life'];
    for (var i = 0; i < maxLives; i++) {
      final hw = 30.0, hh = hw * hat.height / hat.width;
      _drawImage(
        canvas,
        hat,
        Rect.fromLTWH(safeArea.left + 20 + i * 36.0, top + 76, hw, hh),
        opacity: i < lives ? 1 : 0.2,
      );
    }

    for (final hf in hatFlights) {
      final t = (hf.age / HatFlight.flight).clamp(0.0, 1.0);
      final pos =
          Offset.lerp(hf.from, hf.to, t)! -
          Offset(0, math.sin(t * math.pi) * 70);
      final chomp = hf.landed
          ? (hf.age - HatFlight.flight) / HatFlight.chomp
          : 0.0;
      final hw = 30.0 * (1 - 0.5 * chomp), hh = hw * hat.height / hat.width;
      canvas.save();
      canvas.translate(
        pos.dx + (hf.landed ? math.sin(hf.age * 80) * 2 : 0),
        pos.dy,
      );
      canvas.rotate(t * 6);
      _drawImage(
        canvas,
        hat,
        Rect.fromCenter(center: Offset.zero, width: hw, height: hh),
        opacity: 1 - chomp * 0.8,
      );
      if (hf.landed) {
        // A bite taken out of the brim.
        canvas.drawCircle(
          Offset(hw * 0.35, -hh * 0.1),
          hw * 0.22 * (0.5 + chomp),
          Paint()..color = const Color(0xFF2A1608),
        );
      }
      canvas.restore();
    }

    // Pause button
    final pause = _pauseCenter;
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
      Offset(w - safeArea.right - 18, top + 46),
      size: 18,
      color: const Color(0xFFFFCC4D),
      anchor: TextAnchor.topRight,
    );
    _drawImage(
      canvas,
      coin,
      Rect.fromLTWH(
        w - safeArea.right - 18 - goldSize.width - 28,
        top + 46,
        24,
        24,
      ),
    );
    GameText.draw(
      canvas,
      wave == 0 ? 'TUTORIAL' : 'WAVE $wave',
      Offset(w - safeArea.right - 18, top + 74),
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
      statusColor = data.reducedFlashing
          ? const Color(0xFFFFCC4D)
          : _neonColors[(realTime * 8).floor() % _neonColors.length];
    } else if (isHighNoon) {
      status = 'HIGH NOON · 2X · ${highNoonRemaining.ceil()}';
      statusColor = const Color(0xFFFFCC4D);
    } else if (streak >= 2) {
      // Counts up to High Noon; past it (High Noon used, or on its way)
      // it reads as a plain streak, never "20/8".
      status = streak < Tuning.highNoonStreak
          ? 'STREAK $streak/${Tuning.highNoonStreak}'
          : 'STREAK $streak';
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
        maxWidth: math.max(1.0, w - safeArea.horizontal - 24),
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
        _complaintsPerHat,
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
      final blink = data.reducedFlashing
          ? 1.0
          : 0.4 + 0.6 * (0.5 + 0.5 * math.cos(realTime * math.pi * 2 / 0.44));
      canvas.drawRect(
        Rect.fromCenter(center: Offset(w / 2, cy), width: w, height: 150),
        Paint()..color = const Color(0xE0990805),
      );
      final icon = weapon.iconAsset;
      if (icon != null) {
        final img = art[icon];
        canvas.save();
        canvas.translate(w * 0.17, cy);
        canvas.rotate(math.sin(realTime * 40) * 0.3 * MotionPrefs.scale);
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
      GameText.draw(
        canvas,
        'CLOGGED!',
        Offset(w / 2 + 30, cy - 36),
        size: 42,
        opacity: blink,
      );
      GameText.draw(
        canvas,
        'TAP THE GUN ${Tuning.tapsToUnclog} TIMES!',
        Offset(w / 2 + 30, cy + 4),
        size: 19,
        maxWidth: math.max(1.0, w - safeArea.horizontal - 100),
        color: const Color(0xFFFFD94D),
        font: GameText.deadpan,
      );
      const total = Tuning.tapsToUnclog;
      final filled = (unclogProgress * total).floor().clamp(0, total);
      GameText.draw(
        canvas,
        'TAP ${'●' * filled}${'○' * (total - filled)}',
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
      final jitter = Offset.zero; // keep instructional text stable and readable
      GameText.draw(
        canvas,
        tutorialText!,
        r.center + jitter,
        size: 18,
        font: GameText.deadpan,
        maxWidth: w - 60,
        opacity: data.reducedFlashing
            ? 1
            : 0.85 + 0.15 * math.sin(realTime * 40),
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
}

/// A vending-machine prize: drops out of the slot with gravity, bounces
/// twice on the ground, then fades.
class _VendDrop {
  _VendDrop(this.asset, this.x, this.y, this.vx) : spin = rand(-4, 4), vy = -60;
  final String asset;
  double x, y, vx, vy, spin;
  double rot = 0, age = 0;
  int bounces = 0;

  bool update(double dt, double floor) {
    age += dt;
    vy += 1400 * dt;
    x += vx * dt;
    y += vy * dt;
    rot += spin * dt;
    if (y > floor && vy > 0) {
      y = floor;
      if (bounces < 2) {
        vy *= -0.38; // a small, settling bounce
        vx *= 0.5;
        spin *= 0.4;
        bounces++;
      } else {
        vy = 0;
        vx *= decay60(0.8, dt); // ground friction, the same at any frame rate
        spin = 0;
      }
    }
    return age < 1.6;
  }

  double get alpha => age < 1.1 ? 1 : (1 - (age - 1.1) / 0.5).clamp(0.0, 1.0);
}

// Linda and the tiny aliens, one scene per place.
//
// After the UFO incident at the Drive-Thru the three aliens are stranded,
// and they turn up wherever Patty's shift goes next:
//   - the abandoned gas station: they try to fill up the saucer;
//   - the county fair: they judge Linda in a livestock contest she did not
//     enter;
//   - the fair after hours: glow sticks. The nervous one can't crack his,
//     then can, and the leader gives Linda a pair of glowing antennae.
//     (No saucer: the abduction only ever happens at the Drive-Thru.)
//
// Scenes are scripts on the game clock. They're purely background: nothing
// here can be shot, blocks a shot or changes the fight. The game reads the
// cues each scene emits to play sounds and hand lines to the dialogue
// manager (banter.dart), so nobody talks over anybody.

import 'dart:math' as math;

import 'story_director.dart';

import 'tiny_aliens.dart';

enum AlienSceneKind { gasPump, judging, glowParty, curtainCall }

class AlienScene {
  AlienScene._(
    this.kind, {
    required this.screenW,
    required this.groundY,
    required this.height,
    required this.lindaX,
    math.Random? rng,
  }) : _rng = rng ?? math.Random() {
    for (var i = 0; i < 3; i++) {
      aliens.add(
        TinyAlien(i, x: screenW + height * (1 + i * 1.3), y: groundY)
          ..facing = -1
          ..pose = AlienPose.walking,
      );
    }
  }

  /// The aliens find a rusty pump and try to refuel the (broken) saucer.
  /// Linda watches from a safe distance.
  factory AlienScene.gasPump({
    required double screenW,
    required double groundY,
    required double height,
    math.Random? rng,
  }) => AlienScene._(
    AlienSceneKind.gasPump,
    screenW: screenW,
    groundY: groundY,
    height: height,
    lindaX: screenW * 0.22,
    rng: rng,
  );

  /// Linda stands in the show ring; three judges hold up tiny scorecards.
  factory AlienScene.judging({
    required double screenW,
    required double groundY,
    required double height,
    math.Random? rng,
  }) => AlienScene._(
    AlienSceneKind.judging,
    screenW: screenW,
    groundY: groundY,
    height: height,
    lindaX: screenW * 0.3,
    rng: rng,
  );

  /// After hours at the fair: glow sticks, and a present for Linda.
  factory AlienScene.glowParty({
    required double screenW,
    required double groundY,
    required double height,
    math.Random? rng,
  }) => AlienScene._(
    AlienSceneKind.glowParty,
    screenW: screenW,
    groundY: groundY,
    height: height,
    lindaX: screenW * 0.3,
    rng: rng,
  );

  /// The ending's curtain call: Linda and the three wander back on to see
  /// how it turned out. The eager one can't stop hopping.
  factory AlienScene.curtainCall({
    required double screenW,
    required double groundY,
    required double height,
    math.Random? rng,
  }) => AlienScene._(
    AlienSceneKind.curtainCall,
    screenW: screenW,
    groundY: groundY,
    height: height,
    lindaX: screenW * 0.3,
    rng: rng,
  );

  final AlienSceneKind kind;
  final double screenW, groundY, height;
  final math.Random _rng;
  final aliens = <TinyAlien>[];

  /// Where Linda stands for the scene (she faces the aliens, to the right).
  final double lindaX;

  /// Set when the scene is over and Linda should wander off.
  bool lindaLeaves = false;

  double t = 0;
  bool done = false;

  /// Where the scene is, for the Story Director: the walk-on builds, the
  /// joke itself is the payoff (hats are safe while it plays), and
  /// everyone wandering off is the resolve.
  StoryStage get stage {
    if (lindaLeaves) return StoryStage.resolve;
    final len = switch (kind) {
      AlienSceneKind.gasPump => gasPumpLength,
      AlienSceneKind.judging => judgingLength,
      AlienSceneKind.glowParty => glowPartyLength,
      AlienSceneKind.curtainCall => 14.0,
    };
    return t < len * 0.3 ? StoryStage.buildup : StoryStage.payoff;
  }

  // --- The gas pump --------------------------------------------------------

  /// The pump's centre, standing on the ground line.
  /// Left of centre: the right side of the lot is a parked truck.
  double get pumpX => screenW * 0.6;
  double get pumpH => height * 1.7;

  /// Where the nozzle is (in the leader's hands, or hung on the pump).
  double nozzleX = 0, nozzleY = 0;
  bool nozzleHeld = false;

  /// Fuel spraying everywhere except the saucer (0-1).
  double spray = 0;

  // --- After hours ----------------------------------------------------------

  /// The nervous one's glow stick: not cracked yet, then lit (and dropped in
  /// the excitement, where it lies glowing until he picks it up).
  bool nervousLit = false, nervousDropped = false;
  double dropX = 0;

  /// The leader has handed Linda her glowing antennae.
  bool gifted = false;

  // --- The judging ---------------------------------------------------------

  /// The scores, decided when the scene starts. The nervous judge's first
  /// card is a mistake he fixes under Linda's stare.
  late final String leaderScore = _pick(const ['9.5', '9.8', '9.7']);
  late final String lowScore = _pick(const ['3', '4.5', '2']);

  String _pick(List<String> xs) => xs[_rng.nextInt(xs.length)];

  /// Seconds until each scene wraps up and everyone has left.
  static const gasPumpLength = 16.0,
      judgingLength = 16.5,
      glowPartyLength = 13.5;

  // Cue names the game listens for.
  static const cueConfer = 'confer',
      cueHop = 'hop',
      cueClank = 'clank',
      cueSpray = 'spray',
      cueThud = 'thud',
      cueEep = 'eep',
      cueCard = 'card',
      cueStare = 'stare',
      cueFix = 'fix',
      cueCrack = 'crack',
      cueGive = 'give',
      cueWrapUp = 'wrapUp';

  double get _walk => height * 1.35;

  /// Advances by [dt]; returns the cues that fired this frame, in order.
  List<String> update(double dt) {
    if (done) return const [];
    final before = t;
    t += dt;
    bool at(double s) => before < s && t >= s;
    final cues = <String>[];
    for (final a in aliens) {
      a.t += dt;
      if (a.hop > 0) a.hop = math.max(0, a.hop - dt);
    }
    switch (kind) {
      case AlienSceneKind.gasPump:
        _gasPump(dt, at, cues);
      case AlienSceneKind.judging:
        _judging(dt, at, cues);
      case AlienSceneKind.glowParty:
        _glowParty(dt, at, cues);
      case AlienSceneKind.curtainCall:
        _curtainCall(dt, at, cues);
    }
    _nervousGlances(dt);
    if (aliens.every((a) => a.pose == AlienPose.gone) && lindaLeaves) {
      done = true;
    }
    return cues;
  }

  // Walks [a] toward [x] at his own pace; true once he's there.
  bool _walkTo(TinyAlien a, double x, double dt) {
    final pace = switch (a.role) {
      AlienRole.leader => 1.0,
      AlienRole.eager => 1.3,
      AlienRole.nervous => 0.8,
    };
    final d = x - a.x;
    final step = _walk * pace * dt;
    if (d.abs() <= step) {
      a.x = x;
      if (a.pose == AlienPose.walking) {
        a
          ..pose = AlienPose.standing
          ..t = 0;
      }
      return true;
    }
    a
      ..facing = d > 0 ? 1 : -1
      ..x += step * d.sign
      ..stride += step;
    if (a.pose == AlienPose.standing) a.pose = AlienPose.walking;
    return false;
  }

  void _leave(TinyAlien a, double dt, int dir) {
    if (a.pose == AlienPose.gone) return;
    if (a.pose != AlienPose.walking && a.pose != AlienPose.running) {
      a.pose = AlienPose.walking;
    }
    a.facing = dir;
    final pace = a.role == AlienRole.nervous ? 1.25 : 1.0; // hurrying after
    final step = _walk * pace * dt;
    a
      ..x += dir * step
      ..stride += step;
    if (dir > 0 ? a.x > screenW + height : a.x < -height) {
      a.pose = AlienPose.gone;
    }
  }

  /// The nervous one keeps checking behind him while he's standing about.
  double _glance = 1.2;
  void _nervousGlances(double dt) {
    final n = aliens[2];
    if (n.pose != AlienPose.standing) return;
    _glance -= dt;
    if (_glance <= 0) {
      n.facing = -n.facing;
      _glance = n.facing == _homeFacing ? 1.4 + _rng.nextDouble() : 0.45;
    }
  }

  int get _homeFacing => kind == AlienSceneKind.gasPump ? 1 : -1;

  void _curtainCall(double dt, bool Function(double) at, List<String> cues) {
    final leader = aliens[0], eager = aliens[1], nervous = aliens[2];
    if (_walkTo(eager, lindaX + height * 2.4, dt)) eager.facing = -1;
    if (_walkTo(leader, lindaX + height * 3.5, dt)) leader.facing = -1;
    if (_walkTo(nervous, lindaX + height * 4.7, dt)) nervous.facing = -1;
    // Once he's there, every second or so: hop.
    if (eager.pose == AlienPose.standing && eager.hop <= 0 && eager.t > 0.4) {
      eager
        ..hop = 0.35
        ..t = 0;
      cues.add(cueHop);
    }
  }

  void _glowParty(double dt, bool Function(double) at, List<String> cues) {
    final leader = aliens[0], eager = aliens[1], nervous = aliens[2];
    if (t < 7.6) {
      if (_walkTo(eager, lindaX + height * 2.3, dt)) eager.facing = -1;
      if (_walkTo(leader, lindaX + height * 3.4, dt)) leader.facing = -1;
      if (_walkTo(nervous, lindaX + height * 4.6, dt)) nervous.facing = -1;
    }
    // The eager one dances whenever he's standing still.
    if (eager.pose == AlienPose.standing &&
        eager.hop <= 0 &&
        eager.t > 0.7 &&
        t < 11) {
      eager
        ..hop = 0.35
        ..t = 0;
    }
    if (at(5.2)) {
      // Bend, bend, bend...
      nervous.hop = 0.2;
      cues.add(cueCrack);
    }
    if (at(6.4)) {
      // ...it lights. He was not ready for that.
      nervousLit = true;
      nervousDropped = true;
      dropX = nervous.x - height * 0.3;
      nervous
        ..pose = AlienPose.tripped
        ..t = 0;
      cues.add(cueEep);
    }
    if (nervous.pose == AlienPose.tripped && nervous.t >= 0.8) {
      nervous
        ..pose = AlienPose.standing
        ..t = 0;
    }
    if (t >= 7.6 && t < 10.4) {
      // The leader walks over to Linda with something for her.
      _walkTo(leader, lindaX + height * 1.1, dt);
    }
    if (at(8.9)) {
      gifted = true;
      cues.add(cueGive);
    }
    if (at(9.6) && nervousDropped) {
      // Picked up, carefully, at arm's length.
      nervousDropped = false;
      nervous.hop = 0.2;
    }
    if (at(10.2)) cues.add(cueWrapUp);
    if (t >= 11.6) {
      lindaLeaves = true;
      for (final a in aliens) {
        if (a.pose == AlienPose.tripped) continue;
        if (a.role == AlienRole.nervous && t < 12.0) continue;
        _leave(a, dt, 1);
      }
    }
  }

  void _gasPump(double dt, bool Function(double) at, List<String> cues) {
    final leader = aliens[0], eager = aliens[1], nervous = aliens[2];
    // Hung on the pump unless someone's holding it.
    if (!nozzleHeld) {
      nozzleX = pumpX - height * 0.28;
      nozzleY = groundY - pumpH * 0.55;
    }
    if (t < 6) {
      // Arrive and gather at the pump; the nervous one stops on the far
      // side of it, peeking round.
      if (_walkTo(leader, pumpX - height * 0.9, dt)) leader.facing = 1;
      if (_walkTo(eager, pumpX - height * 1.9, dt)) eager.facing = 1;
      if (_walkTo(nervous, pumpX + height * 0.95, dt)) nervous.facing = -1;
    }
    if (at(6)) {
      for (final a in aliens) {
        a
          ..pose = AlienPose.standing
          ..facing = a.x < pumpX ? 1 : -1;
      }
      cues.add(cueConfer);
    }
    if (at(7.2)) {
      // The eager one volunteers as a step ladder; the leader climbs up.
      eager
        ..x = pumpX - height * 0.62
        ..hop = 0.3;
      leader
        ..x = eager.x
        ..y = groundY - height * 0.72;
      cues.add(cueHop);
    }
    if (at(8.4)) {
      nozzleHeld = true;
      cues.add(cueClank);
    }
    if (nozzleHeld) {
      // Waving it about, pointed every way but the right one.
      final wave = math.sin(t * 5) * 0.5;
      nozzleX = leader.x + height * (0.32 + 0.08 * wave);
      nozzleY = leader.y - height * (0.62 + 0.1 * wave);
    }
    if (at(9.4)) {
      spray = 1;
      cues.add(cueSpray);
      nervous
        ..pose = AlienPose.tripped
        ..t = 0;
      cues.add(cueEep);
    }
    if (t > 9.4 && t < 10.6) {
      spray = 1;
    } else if (spray > 0) {
      spray = math.max(0, spray - dt * 3);
    }
    if (nervous.pose == AlienPose.tripped && nervous.t >= 0.8) {
      nervous
        ..pose = AlienPose.standing
        ..t = 0;
    }
    if (at(10.6)) {
      // The step ladder gives out.
      nozzleHeld = false;
      leader
        ..pose = AlienPose.falling
        ..vy = -140
        ..spin = 6;
      eager
        ..pose = AlienPose.sprawled
        ..t = 0;
    }
    if (leader.pose == AlienPose.falling) {
      leader
        ..vy += AlienParade.gravity * dt
        ..y += leader.vy * dt
        ..x -= height * 0.8 * dt
        ..rotation += leader.spin * dt;
      if (leader.y >= groundY) {
        leader
          ..y = groundY
          ..pose = AlienPose.sprawled
          ..t = 0;
        cues.add(cueThud);
      }
    }
    for (final a in [leader, eager]) {
      if (a.pose == AlienPose.sprawled) {
        a.rotation = a.t < AlienParade.sprawlTime / 2 ? -math.pi / 2 : 0;
        if (a.t >= AlienParade.sprawlTime * 1.6) {
          a
            ..pose = AlienPose.standing
            ..rotation = 0
            ..t = 0;
        }
      }
    }
    if (at(12.4)) cues.add(cueWrapUp);
    if (t >= 13.6) {
      // Off they go after Linda, the nervous one last.
      lindaLeaves = true;
      for (final a in aliens) {
        if (a.pose == AlienPose.sprawled || a.pose == AlienPose.falling) {
          continue;
        }
        if (a.role == AlienRole.nervous && t < 14.2) continue;
        _leave(a, dt, -1);
      }
    }
  }

  void _judging(double dt, bool Function(double) at, List<String> cues) {
    final leader = aliens[0], eager = aliens[1], nervous = aliens[2];
    // The judges' table: eager nearest Linda, the leader in the middle, the
    // nervous one as far from the cow as the job allows.
    if (t < 5.5) {
      if (_walkTo(eager, lindaX + height * 2.6, dt)) eager.facing = -1;
      if (_walkTo(leader, lindaX + height * 3.7, dt)) leader.facing = -1;
      if (_walkTo(nervous, lindaX + height * 4.9, dt)) nervous.facing = -1;
    }
    if (at(5.5)) {
      for (final a in aliens) {
        a
          ..pose = AlienPose.standing
          ..facing = -1;
      }
      eager.card = '10';
      leader.card = leaderScore;
      nervous.card = lowScore;
    }
    if (at(6.0)) {
      eager.hop = 0.35;
      cues.add(cueCard);
    }
    if (at(6.8)) cues.add(cueCard);
    if (at(7.6)) cues.add(cueCard);
    void raise(TinyAlien a, double from, double until) {
      final up = t >= from && t < until;
      a.cardUp = up
          ? math.min(1, a.cardUp + dt * 6)
          : math.max(0, a.cardUp - dt * 5);
    }

    raise(eager, 6.0, 13.0);
    raise(leader, 6.8, 13.0);
    // Down for the fix, then back up with the right answer.
    raise(nervous, 7.6, 13.0);
    if (at(8.6)) cues.add(cueStare);
    if (at(9.8)) {
      nervous.card = '10';
      nervous.hop = 0.25;
      cues.add(cueFix);
      cues.add(cueEep);
    }
    if (at(11.0)) cues.add(cueWrapUp);
    if (t >= 13.6) {
      lindaLeaves = true;
      for (final a in aliens) {
        if (a.cardUp > 0) continue;
        a.card = null;
        if (a.role == AlienRole.nervous && t < 14.0) continue;
        _leave(a, dt, 1);
      }
    }
  }
}

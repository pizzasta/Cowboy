import 'dart:math' as math;

/// What a tiny alien is doing right now.
enum AlienPose {
  /// Not out of the saucer yet.
  waiting,

  /// Tumbling out of the hatch.
  falling,

  /// Landed in a heap, collecting himself.
  sprawled,

  /// On his feet, scratching his chin: which way was it again?
  standing,

  /// Walking in single file behind the leader.
  walking,

  /// Face-planted (only ever the last one).
  tripped,

  /// Running to catch up after the trip.
  running,

  /// Off screen.
  gone,
}

/// Who each of the three is. They never get names on screen, only habits.
enum AlienRole {
  /// In charge, or thinks so: walks first, steady and upright, points.
  leader,

  /// Thrilled by everything: bouncy walk, hops when something happens.
  eager,

  /// Would rather be anywhere else: slow, glances over his shoulder, trips.
  nervous,
}

/// One very small alien.
class TinyAlien {
  TinyAlien(this.index, {required this.x, required this.y, this.facing = 1});

  final int index;

  /// The same three every time: first out is the leader, then the eager
  /// one, and the nervous one at the back.
  AlienRole get role => AlienRole.values[index % AlienRole.values.length];

  /// 1 facing right, -1 facing left.
  int facing;

  /// A scorecard he's holding up (the fair), and how far up it is (0-1).
  String? card;
  double cardUp = 0;

  /// A little hop of joy, in seconds left.
  double hop = 0;
  double x, y;
  double vy = 0;
  double spin = 0;
  double rotation = 0;

  /// Distance walked, for the walking bob (it stops when he stops).
  double stride = 0;
  AlienPose pose = AlienPose.waiting;
  double t = 0;

  bool get visible => pose != AlienPose.waiting && pose != AlienPose.gone;

  /// Spinning through the air or lying where he landed: drawn rotated about
  /// his middle rather than standing on his feet.
  bool get tumbling =>
      pose == AlienPose.falling ||
      (pose == AlienPose.sprawled && t < AlienParade.sprawlTime / 2);

  /// The drawing for what he's doing right now.
  String get sprite => switch (pose) {
    AlienPose.falling => 'alien_tumble',
    AlienPose.sprawled =>
      t < AlienParade.sprawlTime / 2 ? 'alien_tumble' : 'alien_getup',
    AlienPose.standing => 'alien_think',
    AlienPose.tripped =>
      t < AlienParade.stumbleTime ? 'alien_trip' : 'alien_getup',
    _ => 'alien_walk',
  };
}

/// Background comedy after the UFO takes Linda: something goes wrong in the
/// saucer and three ridiculously tiny aliens fall out, pick themselves up and
/// walk off in single file. The last one trips, gets up and runs to catch up.
///
/// Purely decorative: they can't be shot, cost nothing and give nothing.
class AlienParade {
  AlienParade({
    required double hatchX,
    required double hatchY,
    required this.groundY,
    required this.screenW,
    required this.height,
    math.Random? rng,
  }) : _rng = rng ?? math.Random(),
       dir = hatchX < screenW / 2 ? 1 : -1 {
    for (var i = 0; i < count; i++) {
      aliens.add(TinyAlien(i, x: hatchX, y: hatchY, facing: dir));
    }
  }

  static const count = 3;

  /// Seconds between each alien falling out.
  static const dropGap = 0.75;

  /// How long each one lies there (then crawls up) before standing.
  static const sprawlTime = 0.7;

  /// How long each one stands there, puzzled, before setting off.
  static const standTime = 0.45;

  /// How long the trip's stumble lasts before he's on all fours.
  static const stumbleTime = 0.3;

  /// The last alien's trip: how far into his walk, and how long he's down.
  static const tripAfter = 1.1, tripTime = 0.7;

  final double groundY, screenW;

  /// Each alien's drawn height (they're tiny: about a third of Linda).
  final double height;

  /// They walk toward the farther edge, away from where the saucer stopped.
  final int dir;
  final math.Random _rng;
  final aliens = <TinyAlien>[];
  double _t = 0;

  double get walkSpeed => height * 1.5;
  double get runSpeed => walkSpeed * 2.6;
  static const gravity = 900.0;

  bool get done => aliens.every((a) => a.pose == AlienPose.gone);

  /// True once all three are on their feet and walking.
  bool get allLanded =>
      aliens.every((a) => a.pose.index >= AlienPose.walking.index);

  void update(double dt) {
    _t += dt;
    for (final a in aliens) {
      a.t += dt;
      switch (a.pose) {
        case AlienPose.waiting:
          if (_t >= a.index * dropGap) {
            a
              ..pose = AlienPose.falling
              ..t = 0
              ..vy = 20
              ..spin = (_rng.nextBool() ? 1 : -1) * (5 + _rng.nextDouble() * 3)
              // A little sideways spill out of the hatch.
              ..x += (_rng.nextDouble() - 0.5) * height * 0.6;
          }
        case AlienPose.falling:
          a.vy += gravity * dt;
          a.y += a.vy * dt;
          a.rotation += a.spin * dt;
          if (a.y >= groundY) {
            a
              ..y = groundY
              ..pose = AlienPose.sprawled
              ..t = 0;
          }
        case AlienPose.sprawled:
          // Settle flat (upside-down art lying on its side), then stand up.
          a.rotation +=
              (math.pi / 2 * -dir - a.rotation) * math.min(1, dt * 12);
          if (a.t >= sprawlTime / 2) a.rotation = 0; // crawling up
          if (a.t >= sprawlTime) {
            a
              ..pose = AlienPose.standing
              ..t = 0
              ..rotation = 0;
          }
        case AlienPose.standing:
          if (a.t >= standTime) {
            a
              ..pose = AlienPose.walking
              ..t = 0;
          }
        case AlienPose.walking:
          _walk(a, dt, walkSpeed);
          if (a.index == count - 1 && a.t >= tripAfter && a.stride > 0) {
            a
              ..pose = AlienPose.tripped
              ..t = 0
              ..rotation = 0;
          }
        case AlienPose.tripped:
          // Stumbles over a pebble, then scrambles up off all fours.
          if (a.t < stumbleTime) _walk(a, dt, walkSpeed * 0.5);
          if (a.t >= tripTime) {
            a
              ..pose = AlienPose.running
              ..t = 0
              ..rotation = 0;
          }
        case AlienPose.running:
          final ahead = aliens[a.index - 1];
          final gap = (ahead.x - a.x) * dir;
          // Runs until he's back in line, then falls in step.
          if (ahead.pose == AlienPose.gone || gap > height * 1.1) {
            _walk(a, dt, runSpeed);
          } else {
            a.pose = AlienPose.walking;
            a.t = -999; // never trips twice
            _walk(a, dt, walkSpeed);
          }
        case AlienPose.gone:
          break;
      }
    }
  }

  void _walk(TinyAlien a, double dt, double speed) {
    a.x += dir * speed * dt;
    a.stride += speed * dt;
    if (dir > 0 ? a.x > screenW + height : a.x < -height) {
      a.pose = AlienPose.gone;
    }
  }
}

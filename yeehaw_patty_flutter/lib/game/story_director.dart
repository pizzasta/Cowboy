/// The Story Director: decides *when* the story happens.
///
/// Story moments (Linda's walk and the UFO in Wave 1, the alien scenes at
/// the gas station and the fair, the chapter conversations, the big
/// reveals) are never fired by a bare timer. Each frame the game hands the
/// director a [StoryMoment] (how many burgers are out, how fast new ones
/// come, how hard the player is shooting, hazards, bosses, who is talking,
/// what is on the screen, how much of the wave is left) and the director
/// answers: may this begin now, how hard should the line ease off while it
/// plays, and is this the bit people must be allowed to watch (no hats
/// lost)?
///
/// Waiting is not free: the longer an important moment has waited for a
/// lull, the lower its bar, so it always happens (a story beat is never
/// skipped), and there are never long stretches of nothing.
///
/// Pure logic, no Flame: unit-tested in test/story_director_test.dart.
library;

import 'dart:math' as math;

/// The game, as the director sees it this frame.
class StoryMoment {
  const StoryMoment({
    this.enemies = 0,
    this.cap = 6,
    this.spawnPressure = 0.5,
    this.shotHeat = 0,
    this.hazard = false,
    this.special = false,
    this.boss = false,
    this.talking = false,
    this.announcing = false,
    this.fever = false,
    this.waveLeft = 99,
  });

  /// Live burgers (and friends) on screen, and the most allowed at once.
  final int enemies, cap;

  /// How fast the line is sending them, 0 (trickle) .. 1 (flat out).
  final double spawnPressure;

  /// Recent shooting: shots in about the last two seconds.
  final double shotHeat;

  /// A hazard running (clog, ice cream machine, frozen gun, ranch).
  final bool hazard;

  /// A special target out (ranch packet, ghost pepper, slider box).
  final bool special;

  /// A boss, a manager's special or an angry customer.
  final bool boss;

  /// Someone is mid-sentence (Alvie, Patty, Linda, a conversation).
  final bool talking;

  /// A banner, the intercom or a postcard is up.
  final bool announcing;

  /// The Fever Dream (the world is upside down; the story waits).
  final bool fever;

  /// Seconds of regular wave left (the director plans around it).
  final double waveLeft;
}

/// How much a moment matters.
enum StoryWeight {
  /// Flavor: a mutter, a walk-by. Only in a real lull; fine to skip.
  flavor,

  /// The story: must happen, in a calm moment if at all possible.
  essential,

  /// A reveal that needs the floor: waits for the screen to clear.
  major,
}

class StoryDirector {
  StoryDirector._();

  /// How calm the moment is: 0 (swamped) .. 1 (nothing going on).
  static double calm(StoryMoment m) {
    if (m.boss || m.fever) return 0;
    final crowd = (m.enemies / math.max(1, m.cap)).clamp(0.0, 1.0);
    final shooting = (m.shotHeat / 5).clamp(0.0, 1.0);
    var c =
        1 -
        crowd * 0.55 -
        m.spawnPressure.clamp(0.0, 1.0) * 0.2 -
        shooting * 0.25;
    if (m.hazard) c -= 0.35;
    if (m.special) c -= 0.2;
    return c.clamp(0.0, 1.0);
  }

  /// The calm a moment of [weight] asks for before it begins.
  static double bar(StoryWeight weight) => switch (weight) {
    StoryWeight.flavor => 0.6,
    StoryWeight.essential => 0.55,
    StoryWeight.major => 0.7,
  };

  /// Seconds after which an important moment stops being choosy.
  static double patience(StoryWeight weight) => switch (weight) {
    StoryWeight.flavor => double.infinity,
    StoryWeight.essential => 7,
    StoryWeight.major => 10,
  };

  /// Whether a moment of [weight] may begin now, having waited [waited]
  /// seconds for a lull.
  ///
  /// Never on top of a boss, a hazard, the Fever Dream, an announcement or
  /// someone talking (talking is waited out for a few seconds at most).
  /// Otherwise it wants the calm of its [bar]; the bar comes down the
  /// longer it has waited, so the story is never skipped and the player is
  /// never left waiting on it.
  static bool mayBegin(StoryMoment m, StoryWeight weight, {double waited = 0}) {
    if (m.boss || m.fever || m.hazard || m.announcing) return false;
    if (m.talking && waited < 4) return false;
    final need = bar(weight);
    final p = patience(weight);
    final eased = p.isFinite
        ? need * (1 - (waited / p).clamp(0.0, 1.0) * 0.75)
        : need;
    // A moment that has waited its full patience goes in the next gap
    // between hazards and announcements, however busy the road.
    if (p.isFinite && waited >= p * 1.6) return true;
    return calm(m) >= eased;
  }

  /// How fast the line keeps coming while a moment plays, by its stage:
  /// a little thinner while it builds, a trickle at the payoff (never a
  /// dead stop: the road is never empty for long).
  static double spawnPace(StoryStage stage) => switch (stage) {
    StoryStage.none => 1,
    StoryStage.buildup => 0.7,
    StoryStage.approach => 0.4,
    StoryStage.payoff => 0.25,
    // Back up to speed fast: after the UFO, Wave 1's close felt idle.
    StoryStage.resolve => 0.9,
  };

  /// The stretch where the player is meant to be watching: whatever
  /// reaches Patty then splats on the counter instead of costing a hat.
  static bool protects(StoryStage stage) =>
      stage == StoryStage.approach || stage == StoryStage.payoff;
}

/// Where a story moment is, from the director's point of view.
enum StoryStage {
  none,

  /// Setting up: Linda wandering, aliens walking in.
  buildup,

  /// About to happen: the saucer is coming.
  approach,

  /// The joke itself: the beam, the parade, the scene's punchline.
  payoff,

  /// Winding down: everyone wanders off, the line picks back up.
  resolve,
}

// ---------------------------------------------------------------------------
// Wave 1: Linda wanders on, the UFO takes her, the tiny aliens fall out.
// ---------------------------------------------------------------------------

enum WanderPhase {
  /// Normal play first (about five seconds), then a lull.
  settle,

  /// Linda ambles in from the edge of the field.
  enter,

  /// She stops and looks around (for what, nobody knows).
  lookAround,

  /// She turns and wanders back the way she came.
  turnBack,

  /// She settles to chew; the player has had time to notice her.
  idle,

  /// The UFO is coming (waits for a lull).
  ufo,

  /// The abduction and the parade are playing (the game's own scenes).
  show,

  /// Done: the line picks back up.
  done,
}

/// What the game should do with Linda (or the UFO) this frame.
enum WanderCue {
  enter,
  stop,
  lookLeft,
  lookRight,
  turn,
  walk,
  chew,
  say,

  /// "Hey, watch this": the line is about to go quiet for the saucer, so
  /// the game gives a sound first (the silence then reads as a comic beat,
  /// not dead air).
  hush,
  launch,
}

/// The plan for one Wave 1 visit: where Linda enters, where she stops, how
/// long she looks around, what she says. The first time is the same for
/// everyone (the clearest version); encores vary.
class WanderPlan {
  const WanderPlan({
    required this.fromLeft,
    required this.settle,
    required this.stopAt,
    required this.backTo,
    required this.lookFor,
    required this.noticeFor,
    required this.line,
  });

  /// She walks in from the left edge (else the right).
  final bool fromLeft;

  /// Seconds of normal play before she is due.
  final double settle;

  /// Where she stops, as a fraction of the way across from her side.
  final double stopAt;

  /// How far back she wanders after turning (same measure).
  final double backTo;

  /// How long she stands looking around.
  final double lookFor;

  /// Seconds on screen before the saucer may come.
  final double noticeFor;

  /// Her one line (said while she looks around), or null for silence.
  final String? line;

  /// Everyone's first time: in from the left, a good long look.
  static const first = WanderPlan(
    fromLeft: true,
    settle: 5,
    stopAt: 0.38,
    backTo: 0.22,
    lookFor: 2.4,
    noticeFor: 10,
    line: "I'M NOT HERE. THIS IS A COW.",
  );

  /// A later visit: the same walk, told a little differently.
  static WanderPlan encore(math.Random rng, List<String> lines) {
    double r(double a, double b) => a + rng.nextDouble() * (b - a);
    return WanderPlan(
      // The stand fills the right of the field: she comes from the left.
      fromLeft: true,
      settle: r(5, 9),
      stopAt: r(0.3, 0.42),
      backTo: r(0.16, 0.26),
      lookFor: r(1.6, 2.8),
      noticeFor: r(8, 12),
      // She always has something to say before the saucer comes.
      line: lines[rng.nextInt(lines.length)],
    );
  }
}

/// Wave 1's story, step by step. It decides what happens next and when;
/// the game moves Linda, launches the saucer and runs the parade.
class LindaWander {
  LindaWander(this.plan);

  final WanderPlan plan;
  WanderPhase phase = WanderPhase.settle;

  /// Seconds in the current phase, and waiting for a lull.
  double t = 0, waited = 0;

  /// Seconds Linda has been on screen.
  double onScreen = 0;

  /// Her line has been said (the game sets this; it waits for the floor,
  /// so she keeps looking around a little longer rather than be cut).
  bool lineSaid = false;

  /// Seconds her line has been waiting for the floor (the game gets
  /// pushier about it the longer it waits).
  double sayWaited = 0;

  bool get _wantsLine => plan.line != null && !lineSaid;

  /// The game sets this once the tiny aliens are on their feet and walking
  /// off: the joke has landed, so the line picks back up (resolve) while
  /// they leave, instead of waiting for them to clear the screen.
  bool winding = false;

  /// The stage, for the director's pacing and hat protection.
  StoryStage get stage => switch (phase) {
    WanderPhase.settle || WanderPhase.done => StoryStage.none,
    WanderPhase.enter ||
    WanderPhase.lookAround ||
    WanderPhase.turnBack ||
    WanderPhase.idle => StoryStage.buildup,
    WanderPhase.ufo => StoryStage.approach,
    WanderPhase.show => winding ? StoryStage.resolve : StoryStage.payoff,
  };

  bool get active => phase != WanderPhase.settle && phase != WanderPhase.done;
  bool get finished => phase == WanderPhase.done;

  /// Seconds past [WanderPlan.noticeFor] the saucer waits for her line.
  static const lineGrace = 8.0;

  void _say(List<WanderCue> cues, double dt) {
    sayWaited += dt;
    cues.add(WanderCue.say);
  }

  void _go(WanderPhase p) {
    phase = p;
    t = 0;
    waited = 0;
  }

  /// One step. [clock] is the wave's clock; [lindaX] her position as a
  /// fraction across the screen from her own side (0 at her edge);
  /// [stopCap] how far across she may go before a building is in the
  /// way; [launched] whether the saucer is out; [showing] whether the
  /// abduction or the parade is still playing.
  List<WanderCue> update(
    double dt,
    StoryMoment m, {
    required double clock,
    required double lindaX,
    bool launched = false,
    bool showing = false,
    double stopCap = 1,
  }) {
    t += dt;
    if (active) onScreen += dt;
    final cues = <WanderCue>[];
    switch (phase) {
      case WanderPhase.settle:
        if (clock < plan.settle) break;
        waited += dt;
        // Linda's walk-on is background: a little calm will do, and she
        // never waits more than a few seconds for it.
        if (StoryDirector.mayBegin(m, StoryWeight.flavor) ||
            (waited > 4 && !m.boss && !m.fever)) {
          _go(WanderPhase.enter);
          cues.add(WanderCue.enter);
        }
      case WanderPhase.enter:
        // Never past the edge of her open ground (the stand is beyond it).
        if (lindaX >= math.min(plan.stopAt, stopCap)) {
          _go(WanderPhase.lookAround);
          cues
            ..add(WanderCue.stop)
            ..add(WanderCue.lookLeft);
        }
      case WanderPhase.lookAround:
        // Left... right... (a beat of silence) ...and her line, as soon as
        // nobody else is talking.
        final half = plan.lookFor / 2;
        if (t - dt < half && t >= half) cues.add(WanderCue.lookRight);
        if (_wantsLine && t >= half + 0.3) _say(cues, dt);
        // She looks around a little longer for the floor; if it still isn't
        // free she wanders back and says it on the way (never skipped).
        final lineDone = !_wantsLine || t >= plan.lookFor + 3;
        if (t >= plan.lookFor && lineDone) {
          _go(WanderPhase.turnBack);
          cues
            ..add(WanderCue.turn)
            ..add(WanderCue.walk);
        }
      case WanderPhase.turnBack:
        if (_wantsLine) _say(cues, dt);
        if (lindaX <= plan.backTo || t > 6) {
          _go(WanderPhase.idle);
          cues.add(WanderCue.chew);
        }
      case WanderPhase.idle:
        if (_wantsLine) _say(cues, dt);
        // The saucer waits for her line (a few seconds at most).
        final heard = !_wantsLine || onScreen >= plan.noticeFor + lineGrace;
        if (onScreen >= plan.noticeFor && heard) {
          _go(WanderPhase.ufo);
          cues.add(WanderCue.hush);
        }
      case WanderPhase.ufo:
        if (launched) {
          _go(WanderPhase.show);
          break;
        }
        waited += dt;
        if (StoryDirector.mayBegin(m, StoryWeight.essential, waited: waited)) {
          cues.add(WanderCue.launch);
        }
      case WanderPhase.show:
        if (!showing) _go(WanderPhase.done);
      case WanderPhase.done:
        break;
    }
    return cues;
  }
}

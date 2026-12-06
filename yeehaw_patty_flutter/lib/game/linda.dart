import 'dart:math' as math;

import 'motion.dart';

/// Linda from Accounting: a recurring, harmless background character.
///
/// She is not an enemy: she can't be hurt, can't hurt Patty, and tapping her
/// never fires a shot or breaks a combo. She wanders across the horizon,
/// stops to chew, glares when poked, and knows far too much about the pickles.
///
/// This class is pure logic (timing, state, dialogue) so it can be tested
/// without a running game. YeehawGame draws her and turns events into
/// sounds, discoveries and popups.
class LindaEncounter {
  LindaEncounter({math.Random? rng}) : _rng = rng ?? math.Random() {
    reset();
  }

  final math.Random _rng;

  // ---- Timing (seconds of active gameplay) ----
  // Every run opens with her cameo in a corner of Wave 1 (see [cameo]);
  // after that she wanders back every few minutes, never constantly.
  static const firstMin = 120.0, firstMax = 300.0;
  static const nextMin = 150.0, nextMax = 360.0;

  /// Walking speed in px/s: an unhurried, slightly reluctant amble.
  static const walkSpeed = 24.0;

  /// How often (per second of walking) she stops dead and stares at the
  /// player for a beat, as if she's forgotten why she came.
  static const hitchRate = 0.18;

  // ---- Variants ----
  static const sunglassesChance = 0.12;
  static const accountingChance = 0.18;

  double wait = 0;
  bool visible = false;
  bool sunglasses = false;
  bool accounting = false;

  /// True once the accounting folder has been handed over this appearance.
  bool folderTaken = false;

  /// She's carrying the Missing Ranch Investigation (see YeehawGame).
  bool ranchFolder = false;

  /// She was taken by the UFO. Her next appearance opens with a word on it.
  bool abducted = false;

  /// Back from the saucer with a tiny alien antenna. Nobody mentions it.
  bool antenna = false;

  /// This appearance is the Wave 1 corner cameo.
  bool isCameo = false;

  /// The story is moving her (see LindaWander): no random stops or
  /// mutters of her own, so the scene plays as written.
  bool scripted = false;

  /// Her walking pace, as a multiple of [walkSpeed].
  double pace = 1;
  double x = 0;

  /// The open ground she may roam, as fractions of the screen width. The
  /// game sets it per location so she never walks through a building
  /// (the Drive-Thru's stand fills the right of the field).
  double fieldLo = 0, fieldHi = 1;

  /// A wandering visit is a walk-on, not a crossing: she ambles in to a
  /// spot in the open, idles there, then turns and leaves the way she came.
  double? _stopX;
  bool _turnAfterPause = false;

  /// She has had her moment and is heading back out.
  bool homeward = false;

  /// The edge she comes in from: the one her open ground touches (both
  /// ends open: either).
  bool _enterFromLeft() {
    final left = fieldLo <= 0.02, right = fieldHi >= 0.98;
    if (left && !right) return true;
    if (right && !left) return false;
    return _rng.nextBool();
  }

  /// +1 walking right, -1 walking left.
  int dir = 1;
  LindaMode mode = LindaMode.walk;
  double modeT = 0; // time left in the current idle/look mode
  double age = 0; // time on screen

  /// 0 = standing, 1 = full walking pace. Eases, so she slows to a stop
  /// and ambles back up to speed instead of snapping.
  double speed = 0;

  /// Total distance walked this appearance (drives the leg cycle, so her
  /// legs never skate).
  double distance = 0;

  /// 0 = facing along her path, 1 = head turned to the player. Eased.
  double look = 0;

  /// 0 = head up, 1 = head down grazing. Eased, never snaps.
  double graze = 0;
  int taps = 0; // taps this appearance
  int _lastLine = -1;
  int _lastMutter = -1;

  /// Seconds until she might mutter something to nobody in particular.
  double mutterIn = 6;

  /// Speech bubble text and time left.
  String? line;
  double lineT = 0;

  void reset() {
    visible = false;
    wait = _range(firstMin, firstMax);
    taps = 0;
    line = null;
    scripted = false;
    pace = 1;
  }

  double _range(double a, double b) => a + _rng.nextDouble() * (b - a);

  /// Advances her by [dt]. [allowed] is false in menus, pauses, the tutorial
  /// and endings: the timer then holds. Returns true on the frame she enters.
  bool update(
    double dt, {
    required bool allowed,
    required double screenWidth,
    bool bossFight = false,
  }) {
    if (lineT > 0) {
      lineT -= dt;
      if (lineT <= 0) line = null;
    }
    if (!visible) {
      if (!allowed) return false;
      wait -= dt;
      if (wait > 0) return false;
      // Rarer still during boss fights: usually she waits it out.
      if (bossFight && _rng.nextDouble() > 0.25) {
        wait = 20;
        return false;
      }
      _enter(screenWidth);
      return true;
    }
    age += dt;
    if (_arrival != null && line == null && _inView(screenWidth)) {
      line = _arrival;
      lineT = 3.2;
      _arrival = null;
    }
    // Ease her pace: ~0.6 s to get going, ~0.4 s to settle to a stop.
    // Muttering: an occasional line to nobody, never over a tap reply.
    mutterIn -= scripted ? 0 : dt;
    if (mutterIn <= 0) {
      mutterIn = _range(7, 12);
      if (line == null &&
          taps == 0 &&
          _inView(screenWidth) &&
          _rng.nextDouble() < 0.55) {
        var i = _rng.nextInt(mutters.length);
        if (i == _lastMutter) i = (i + 1) % mutters.length;
        _lastMutter = i;
        line = mutters[i];
        lineT = 2.6;
      }
    }
    final want = mode == LindaMode.walk ? 1.0 : 0.0;
    final rate = want > speed ? dt / 0.6 : dt / 0.4;
    speed = want > speed
        ? math.min(want, speed + rate)
        : math.max(want, speed - rate);
    final eased = speed * speed * (3 - 2 * speed); // smoothstep
    final step = walkSpeed * pace * eased * dt;
    x += dir * step;
    distance += step;
    // Head turns toward the player when she's poked, a bit slower back.
    final lookWant = mode == LindaMode.look ? 1.0 : 0.0;
    // Frame-rate independent: the same turn at 30, 60 or 120 FPS.
    look = approach(look, lookWant, dt, lookWant > look ? 1 / 7 : 1 / 3);
    // She lowers her head to graze, and lifts it again, over ~0.35 s.
    graze = approach(graze, mode == LindaMode.chew ? 1 : 0, dt, 0.35);
    switch (mode) {
      case LindaMode.walk:
        if (scripted) break;
        // Now and then she stops to chew grass, or stops dead and stares
        // at the player for an awkward beat before carrying on.
        final roll = _rng.nextDouble();
        if (roll < dt * 0.12) {
          mode = LindaMode.chew;
          modeT = _range(2.5, 4.5);
        } else if (roll < dt * (0.12 + hitchRate)) {
          mode = LindaMode.look;
          modeT = _range(0.7, 1.3);
        }
      case LindaMode.chew:
      case LindaMode.look:
        modeT -= dt;
        if (modeT <= 0) {
          mode = LindaMode.walk;
          if (_turnAfterPause) {
            _turnAfterPause = false;
            dir = -dir;
            homeward = true;
          }
        }
    }
    // Reached her spot: a pause in the open, then back the way she came.
    final stop = _stopX;
    if (!scripted &&
        stop != null &&
        !homeward &&
        mode == LindaMode.walk &&
        (dir > 0 ? x >= stop : x <= stop)) {
      _stopX = null;
      mode = _rng.nextDouble() < 0.6 ? LindaMode.chew : LindaMode.look;
      modeT = mode == LindaMode.chew ? _range(3, 5) : _range(1.6, 2.6);
      _turnAfterPause = true;
    }
    if ((dir > 0 && x > screenWidth + 60) || (dir < 0 && x < -60)) {
      leave();
    }
    return false;
  }

  /// Off screen; she'll wander back in a few minutes.
  void leave() {
    visible = false;
    isCameo = false;
    scripted = false;
    pace = 1;
    _stopX = null;
    _turnAfterPause = false;
    homeward = false;
    wait = _range(nextMin, nextMax);
  }

  void _enter(double screenWidth, {bool fromLeft = false, bool? random}) {
    visible = true;
    dir = (random ?? true) ? (_enterFromLeft() ? 1 : -1) : (fromLeft ? 1 : -1);
    x = dir > 0 ? -50 : screenWidth + 50;
    // Somewhere in the open ground, not all the way across.
    final span = fieldHi - fieldLo;
    final f = dir > 0
        ? fieldLo + span * _range(0.35, 0.75)
        : fieldHi - span * _range(0.35, 0.75);
    _stopX = screenWidth * f;
    _turnAfterPause = false;
    homeward = false;
    sunglasses = _rng.nextDouble() < sunglassesChance;
    accounting = !sunglasses && _rng.nextDouble() < accountingChance;
    folderTaken = false;
    ranchFolder = false;
    isCameo = false;
    mode = LindaMode.walk;
    age = 0;
    speed = 1; // she enters already walking
    distance = 0;
    look = 0;
    graze = 0;
    taps = 0;
    line = null;
    lineT = 0;
    mutterIn = _range(5, 9);
    antenna = abducted;
    _arrival = null;
    if (abducted) {
      abducted = false;
      // Said once she's in view, not while still off the edge or behind
      // the scenery there (a voice from nowhere reads as Alvie's).
      _arrival = afterUfo[_rng.nextInt(afterUfo.length)];
    }
  }

  /// Her "I'm back" line, held until she's walked into view.
  String? _arrival;

  /// The held arrival line, for a scene that hands it to the banter queue.
  String? takeArrival() {
    final a = _arrival;
    _arrival = null;
    return a;
  }

  /// Far enough in from either edge to be plainly seen.
  static const inViewMargin = 0.15;
  bool _inView(double screenWidth) =>
      x >= screenWidth * inViewMargin && x <= screenWidth * (1 - inViewMargin);

  /// A corner of her open ground, near the edge she came in from.
  double _corner(double screenWidth) =>
      dir > 0 ? screenWidth * (fieldLo + 0.1) : screenWidth * (fieldHi - 0.1);

  /// Wave 1 opening: she's already standing in a corner of the field,
  /// chewing, says her piece, then ambles across and off.
  void cameo(double screenWidth) {
    _enter(screenWidth, random: false, fromLeft: _enterFromLeft());
    isCameo = true;
    x = _corner(screenWidth);
    speed = 0;
    mode = LindaMode.chew;
    modeT = _range(3.5, 4.5);
    // After her piece she ambles a little way into the open, idles, then
    // goes back out of the edge she came from (never across the field).
    accounting = false; // documents are for the wandering visits
    if (line == null) {
      line = openers[_rng.nextInt(openers.length)];
      lineT = 3.2;
    }
    mutterIn = _range(8, 11);
  }

  /// The extended story: she strolls into a corner for her line and stays
  /// put while the conversation plays (no opener of her own).
  void storyVisit(double screenWidth) {
    if (!visible) {
      _enter(screenWidth, random: false, fromLeft: _enterFromLeft());
      x = _corner(screenWidth);
    }
    isCameo = true;
    speed = 0;
    mode = LindaMode.chew;
    modeT = 9;
    accounting = false;
    line = null;
    lineT = 0;
    mutterIn = 14;
  }

  /// Wave 1's story: she ambles in from the edge of the field, slowly,
  /// with no opener of her own (the story gives her a line later).
  void stroll(double screenWidth, {required bool fromLeft}) {
    _enter(screenWidth, random: false, fromLeft: fromLeft);
    x = fromLeft ? -40 : screenWidth + 40;
    _stopX = null; // the story decides where she stops
    _turnAfterPause = false;
    scripted = true;
    pace = 1.4;
    sunglasses = false;
    accounting = false;
    if (!antenna) {
      line = null;
      lineT = 0;
    }
    mutterIn = 99;
  }

  /// The UFO took her: gone until her next (shaken) visit.
  void abduct() {
    abducted = true;
    leave();
    line = null;
  }

  // ---- Lines nobody asked for ----
  static const openers = [
    "DON'T MIND ME. I'M AUDITING.",
    "I'M NOT HERE. THIS IS A COW.",
    'MOO. I MEAN, GOOD AFTERNOON.',
    'I WAS TOLD THERE WOULD BE A BUFFET.',
    'CORPORATE SENT ME TO OBSERVE. MOO.',
  ];

  static const mutters = [
    'THIS GRASS TASTES LIKE FRYER OIL.',
    'DO NOT MAKE EYE CONTACT.',
    "I'LL NEED THAT IN WRITING.",
    'THIS IS NOT IN MY JOB DESCRIPTION.',
    'IS THAT BURGER WALKING? NOT MY DEPARTMENT.',
    'MOO. (PROFESSIONALLY.)',
    'I AM ON A VERY LONG LUNCH.',
  ];

  static const afterUfo = [
    "I DON'T WANT TO TALK ABOUT IT.",
    'THEY HAD QUESTIONS ABOUT THE PICKLES.',
    'I HAVE BEEN PROBED BY BETTER AUDITORS.',
    'WHAT ANTENNA.',
    'NOTHING HAPPENED. MOO.',
    'I WAS AT A CONFERENCE.',
  ];

  // ---- Dialogue: politely unbothered at first, then increasingly fed up ----
  static const lines = [
    'MOO.',
    'THAT IS CLASSIFIED.',
    'ASK ACCOUNTING.',
    "MA'AM, THAT'S THE SUPPLIER.",
    'NOT MY PROBLEM.',
    'I JUST WORK HERE.',
    "THAT WASN'T IN THE BUDGET.",
    'I DID NOT APPROVE THIS.',
    "I'M ON MY LUNCH BREAK.",
    "YOU DIDN'T SEE ME.",
    'PLEASE SUBMIT A TICKET.',
    "THAT'S ABOVE YOUR PAY GRADE.",
    "I'M NOT AUTHORIZED TO DISCUSS THE PICKLES.",
  ];

  /// The later the tap, the snippier the pool (still never hostile).
  static const _calm = [0, 1, 2, 3, 5, 9];
  static const _fedUp = [4, 6, 7, 8, 10, 11, 12];

  /// Taps at which she's annoyed (annoyed moo + frown).
  static const annoyedFrom = 4;

  /// Taps that unlock "Beef With the Supplier".
  static const tapsForSecret = 10;

  /// Linda was poked. She stops, looks at the player, and says something.
  LindaTap tap() {
    taps += 1;
    mode = LindaMode.look;
    modeT = 1.5;
    final pool = taps < annoyedFrom ? _calm : _fedUp;
    var i = pool[_rng.nextInt(pool.length)];
    if (i == _lastLine) i = pool[(pool.indexOf(i) + 1) % pool.length];
    _lastLine = i;
    line = lines[i];
    lineT = 1.8;
    final handsFolder = accounting && !folderTaken;
    if (handsFolder) folderTaken = true;
    return LindaTap(
      line: lines[i],
      annoyed: taps >= annoyedFrom,
      tenTaps: taps == tapsForSecret,
      folder: handsFolder,
    );
  }
}

enum LindaMode { walk, chew, look }

class LindaTap {
  const LindaTap({
    required this.line,
    required this.annoyed,
    required this.tenTaps,
    required this.folder,
  });
  final String line;
  final bool annoyed;
  final bool tenTaps;

  /// The accounting variant hands over a classified document.
  final bool folder;
}

/// The corporate conspiracy, one leaked document at a time.
/// The first one is the original supplier memo (existing save key).
enum LindaDocument {
  extraPickles(
    'document.supplier_memo',
    'Unauthorized Extra Pickles Order',
    'Linda: stop putting extra pickles on Order 001.',
  ),
  missingRanch(
    'document.linda.ranch',
    'Missing Ranch Investigation',
    '400 gallons unaccounted for. Suspect: "the lens."',
  ),
  supplierAgreement(
    'document.linda.supplier',
    'Confidential Burger Supplier Agreement',
    'Clause 9: patties may become sentient "at their own risk."',
  ),
  pattyExperiments(
    'document.linda.experiments',
    'Unapproved Patty Experiments',
    'Batch 7 developed opinions. Batch 8 developed legs.',
  ),
  complaintForm(
    'document.linda.complaint',
    'Employee Complaint Form',
    'Complainant: Alvie. Issue: "No raise. Also, the burgers."',
  ),
  discrepancyReport(
    'document.linda.discrepancy',
    'Accounting Discrepancy Report',
    'Pickle budget exceeded by 9,000%. Approved by: ???',
  );

  const LindaDocument(this.key, this.title, this.blurb);
  final String key;
  final String title;
  final String blurb;

  /// The next document not yet found, in story order (null when all found).
  static LindaDocument? next(Iterable<String> found) {
    for (final d in values) {
      if (!found.contains(d.key)) return d;
    }
    return null;
  }
}

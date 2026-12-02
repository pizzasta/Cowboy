import 'dart:math' as math;

import 'motion.dart';

/// Linda from Accounting: a rare, harmless secret character.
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
  static const _playtest = bool.fromEnvironment('YP_LINDA_PLAYTEST');
  static const firstMin = _playtest ? 2.0 : 90.0;
  static const firstMax = _playtest ? 4.0 : 450.0;
  static const nextMin = _playtest ? 8.0 : 180.0;
  static const nextMax = _playtest ? 12.0 : 600.0;

  /// Walking speed in px/s.
  static const walkSpeed = 34.0;

  // ---- Variants ----
  static const sunglassesChance = 0.12;
  static const accountingChance = 0.18;

  double wait = 0;
  bool visible = false;
  bool sunglasses = false;
  bool accounting = false;

  /// True once the accounting folder has been handed over this appearance.
  bool folderTaken = false;
  double x = 0;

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

  /// Speech bubble text and time left.
  String? line;
  double lineT = 0;

  void reset() {
    visible = false;
    wait = _range(firstMin, firstMax);
    taps = 0;
    line = null;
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
    // Ease her pace: ~0.6 s to get going, ~0.4 s to settle to a stop.
    final want = mode == LindaMode.walk ? 1.0 : 0.0;
    final rate = want > speed ? dt / 0.6 : dt / 0.4;
    speed = want > speed
        ? math.min(want, speed + rate)
        : math.max(want, speed - rate);
    final eased = speed * speed * (3 - 2 * speed); // smoothstep
    final step = walkSpeed * eased * dt;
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
        // Now and then she stops to chew grass.
        if (_rng.nextDouble() < dt * 0.12) {
          mode = LindaMode.chew;
          modeT = _range(2.5, 4.5);
        }
      case LindaMode.chew:
      case LindaMode.look:
        modeT -= dt;
        if (modeT <= 0) mode = LindaMode.walk;
    }
    if ((dir > 0 && x > screenWidth + 60) || (dir < 0 && x < -60)) {
      visible = false;
      wait = _range(nextMin, nextMax);
    }
    return false;
  }

  void _enter(double screenWidth) {
    visible = true;
    dir = _rng.nextBool() ? 1 : -1;
    x = dir > 0 ? -50 : screenWidth + 50;
    sunglasses = _rng.nextDouble() < sunglassesChance;
    accounting = !sunglasses && _rng.nextDouble() < accountingChance;
    folderTaken = false;
    mode = LindaMode.walk;
    age = 0;
    speed = 1; // she enters already walking
    distance = 0;
    look = 0;
    graze = 0;
    taps = 0;
    line = null;
  }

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

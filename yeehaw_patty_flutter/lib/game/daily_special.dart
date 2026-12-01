/// Today's Special: one small challenge per calendar day, picked from the
/// date (so it's the same all day, fully offline) and claimable once.
library;

/// What a run has done so far, for checking the Daily Special.
class RunTally {
  const RunTally({
    required this.wave,
    required this.burgers,
    required this.fries,
    required this.bestStreak,
    required this.saladsShot,
    required this.pettyCrits,
    required this.miniSliders,
    required this.ninetyNines,
  });

  final int wave;
  final int burgers;
  final int fries;
  final int bestStreak;
  final int saladsShot;
  final int pettyCrits;
  final int miniSliders;
  final int ninetyNines;
}

enum DailySpecial {
  comboMeal('THE COMBO MEAL', 'Hit a 10-shot streak (HIGH NOON) in one run.'),
  extraCrispy('EXTRA CRISPY', 'Blast 3 Golden Curly Fries in one run.'),
  holdTheLettuce(
    'HOLD THE LETTUCE',
    'Reach Wave 4 without shooting a single salad.',
  ),
  pettyPlatter('THE PETTY PLATTER', 'Land 2 PETTY CRITs in one run.'),
  bulkOrder('BULK ORDER', 'Blast 40 burgers in one run.'),
  sideOfSliders('SIDE OF SLIDERS', 'Splat 6 mini sliders in one run.'),
  valueMenu('VALUE MENU', 'Shoot 2 99¢ Specials in one run.');

  const DailySpecial(this.title, this.description);
  final String title;
  final String description;

  /// Greasy Gold for serving today's special.
  static const reward = 25;

  /// The special for [day] (local calendar date).
  static DailySpecial forDay(DateTime day) {
    final days = DateTime.utc(
      day.year,
      day.month,
      day.day,
    ).difference(DateTime.utc(2026)).inDays;
    return values[days % values.length];
  }

  bool isMet(RunTally t) => switch (this) {
    comboMeal => t.bestStreak >= 10,
    extraCrispy => t.fries >= 3,
    holdTheLettuce => t.wave >= 4 && t.saladsShot == 0,
    pettyPlatter => t.pettyCrits >= 2,
    bulkOrder => t.burgers >= 40,
    sideOfSliders => t.miniSliders >= 6,
    valueMenu => t.ninetyNines >= 2,
  };
}

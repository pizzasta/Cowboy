/// Optional house rules for a run. Mix and match on the title screen; each
/// one makes the shift harder (or, for one of them, more lucrative) and pays
/// a Greasy Gold bonus to match. High scores are kept per combination.
enum ShiftModifier {
  blackFriday(
    'Black Friday',
    'Double the customers. Burgers spawn twice as often.',
    1.5,
  ),
  understaffed('Understaffed', 'One hat. One life. Good luck.', 2.0),
  budgetCuts(
    'Budget Cuts',
    'Rusty Six-Shooter only, whatever you bought.',
    1.4,
  ),
  extraGreasy('Extra Greasy', 'Everything moves 30% faster.', 1.4),
  noRefunds('No Refunds', "No healing. Alvie keeps his spare hat.", 1.2),
  employeeAppreciation(
    'Employee Appreciation Day',
    '2x Greasy Gold. That is the whole modifier.',
    2.0,
  ),
  oshaNightmare(
    'OSHA Nightmare',
    'Extra ranch, more ice cream machine meltdowns, barrels on a hair trigger.',
    1.5,
  );

  const ShiftModifier(this.title, this.description, this.goldMultiplier);
  final String title;
  final String description;

  /// Greasy Gold multiplier while this modifier is on.
  final double goldMultiplier;

  /// Combined gold bonus for a set of modifiers. Capped so stacking
  /// everything is worth it without breaking the shop economy.
  static double goldFor(Set<ShiftModifier> mods) {
    var m = 1.0;
    for (final mod in mods) {
      m *= mod.goldMultiplier;
    }
    return m.clamp(1.0, maxGoldMultiplier);
  }

  static const double maxGoldMultiplier = 5;

  /// The save key for a combination's high score: "none" for a plain shift,
  /// otherwise the sorted modifier names joined with "+".
  static String keyFor(Set<ShiftModifier> mods) {
    if (mods.isEmpty) return 'none';
    final names = mods.map((m) => m.name).toList()..sort();
    return names.join('+');
  }

  /// Parses a saved list of names, ignoring anything unknown.
  static Set<ShiftModifier> parse(Iterable<String> names) =>
      values.where((m) => names.contains(m.name)).toSet();
}

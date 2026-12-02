class EmployeeCareer {
  /// Burgers blasted (lifetime) needed for each rank, lowest first.
  static const ranks = <(int, String)>[
    (0, 'TRAINEE'),
    (100, 'FRY COOK'),
    (500, 'SHIFT LEAD'),
    (1000, 'ASSISTANT MANAGER'),
    (2500, 'CORPORATE LIABILITY'),
    (10000, 'LEGENDARY OUTLAW'),
  ];

  static String rank(int burgers) => ranks.lastWhere((r) => burgers >= r.$1).$2;

  /// The next rank and the burgers it needs, or null at the top.
  static (int, String)? nextRank(int burgers) {
    for (final r in ranks) {
      if (burgers < r.$1) return r;
    }
    return null;
  }

  static String review(int score, int wave) {
    if (wave >= 10) return 'PROMOTION DENIED. TOO GOOD AT THIS. — ALVIE';
    if (wave >= 7) return 'EXCEEDS EXPECTATIONS. ALSO THE DAMAGE BUDGET.';
    if (wave >= 4) return 'MEETS EXPECTATIONS. MOSTLY.';
    if (score == 0) return 'PLEASE REPORT TO TRAINING.';
    return 'NEEDS IMPROVEMENT. KEEP THE RECEIPT.';
  }
}

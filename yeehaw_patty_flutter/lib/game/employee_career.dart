class EmployeeCareer {
  static String rank(int burgers) {
    if (burgers >= 10000) return 'LEGENDARY OUTLAW';
    if (burgers >= 2500) return 'CORPORATE LIABILITY';
    if (burgers >= 1000) return 'ASSISTANT MANAGER';
    if (burgers >= 500) return 'SHIFT LEAD';
    if (burgers >= 100) return 'FRY COOK';
    return 'TRAINEE';
  }

  static String review(int score, int wave) {
    if (wave >= 10) return 'PROMOTION DENIED. TOO GOOD AT THIS. — ALVIE';
    if (wave >= 7) return 'EXCEEDS EXPECTATIONS. ALSO THE DAMAGE BUDGET.';
    if (wave >= 4) return 'MEETS EXPECTATIONS. MOSTLY.';
    if (score == 0) return 'PLEASE REPORT TO TRAINING.';
    return 'NEEDS IMPROVEMENT. KEEP THE RECEIPT.';
  }
}

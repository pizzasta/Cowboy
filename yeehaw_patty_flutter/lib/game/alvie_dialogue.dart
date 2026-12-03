import 'dart:math' as math;

/// When Alvie has something to say.
enum AlvieMoment {
  miss,
  streak,
  rareEnemy,
  expensivePurchase,
  nearDeath,
  emergencyPowerUp,
  petted,
  bossFight,
  saladShot,
  hatLost,
  fever,
  unclog,
  propBroken,
  linda,
  ufo,
  vending,
  customerShot,
  sighting,
}

/// Alvie the Cat's deadpan running commentary.
///
/// - **Rate-limited:** at most one line every [cooldown] seconds, so he never
///   talks over the action.
/// - **No repeats:** he won't reuse any of his last [memory] lines.
/// - **Promotion-aware:** from Wave 8 he wears the MANAGER badge and talks like it.
class AlvieDialogue {
  AlvieDialogue({this.cooldown = 6, this.memory = 4, math.Random? rng})
    : _rng = rng ?? math.Random();

  /// Minimum seconds between lines.
  final double cooldown;

  /// How many recent lines are never repeated.
  final int memory;
  final math.Random _rng;
  final List<String> _recent = [];
  double _lastSpoke = -1e9;

  static const Map<AlvieMoment, List<String>> lines = {
    AlvieMoment.miss: [
      'That was the sky.',
      'Bold choice. Wrong, but bold.',
      'The burger is over there.',
      '*slow blink*',
      'I could have hit that. I have no thumbs.',
      'I saw that.',
    ],
    AlvieMoment.streak: [
      '...Not bad, cowgirl.',
      'Okay. Okay, cowgirl.',
      'Somebody call the health inspector.',
      'I am, briefly, impressed.',
      'Keep going. I have a bet on you.',
      'Acceptable performance.',
      'Still no raise.',
    ],
    AlvieMoment.rareEnemy: [
      'Ooh. Limited time offer.',
      "Don't let that one get away.",
      "That's off the secret menu.",
      'Rare item. Shoot it respectfully.',
    ],
    AlvieMoment.expensivePurchase: [
      'Big spender. Tip the cat.',
      'That was a lot of grease.',
      "I've seen you buy worse.",
      'No refunds. I checked.',
    ],
    AlvieMoment.nearDeath: [
      "You're down to one hat. Just saying.",
      'One hat left. No pressure.',
      'This is fine. Mostly.',
      "I'm not saying I'd miss you.",
      'Maybe aim at the burgers this time.',
    ],
    AlvieMoment.emergencyPowerUp: [
      "Here. Don't tell Corporate.",
      'Found this under the fryer.',
      'Spare hat. You owe me a tuna.',
    ],
    AlvieMoment.petted: [
      "...Mrrrow. Don't tell anyone.",
      '*purrs in Western*',
      'Ears only. We discussed this.',
      'Acceptable.',
      'Mrrrow. Yeehaw.',
    ],
    AlvieMoment.saladShot: [
      'A salad. Really.',
      'Really? A salad?',
      'That was the healthy option.',
      'Corporate will hear about this.',
      'You shot a vegetable. On purpose?',
    ],
    AlvieMoment.hatLost: [
      'That comes out of your pay.',
      'Hats are free. Dignity is not.',
      'I felt that one.',
    ],
    AlvieMoment.fever: [
      'I am not signing the incident report.',
      'Whatever this is, I want none of it.',
    ],
    AlvieMoment.unclog: [
      'Finally. Back to work.',
      'Shake it like you mean it.',
    ],
    AlvieMoment.linda: [
      "Don't ask Linda about the burgers.",
      "She's not legally allowed to discuss it.",
      'Linda knows too much.',
      'Accounting denied my raise.',
      "Pretend you didn't see her.",
      "She's been here longer than management.",
    ],
    AlvieMoment.propBroken: [
      'That comes out of your pay.',
      "We don't have insurance.",
      'That was company property.',
      'You break it, you buy it.',
      'Accounting is going to love this.',
      'Please stop creating paperwork.',
      'That cactus had a family.',
    ],
    AlvieMoment.ufo: [
      "I'm not seeing this.",
      "That's not our delivery driver.",
      'They can keep that one.',
      "I'm not filing that report.",
      'Even the aliens want a refund.',
    ],
    AlvieMoment.sighting: [
      'Did you see that? Because I did not.',
      "I'm not putting that in the report either.",
      'Nope. Not today.',
      'Eyes on the burgers, cowgirl.',
    ],
    AlvieMoment.customerShot: [
      'Really? A customer?',
      'The customer is always right. Even now.',
      "She's going to want your manager. That's me.",
    ],
    AlvieMoment.vending: [
      'That thing has been broken for years.',
      "I wouldn't eat that.",
      'Finally, something works.',
      "Don't ask for a refund.",
    ],
    AlvieMoment.bossFight: [
      'Here comes management.',
      "I'll be under the porch.",
      'That one has a manager.',
      'Big order incoming.',
    ],
  };

  /// What he says instead once he's been promoted (Wave 8+).
  static const Map<AlvieMoment, List<String>> managerLines = {
    AlvieMoment.miss: [
      "As your manager, I'm writing that up.",
      'Per policy, that was a miss.',
      "I'll be noting this in your review.",
    ],
    AlvieMoment.streak: [
      'Employee of the Month. Probably.',
      'Corporate is watching. Keep it up.',
      'This is why I promoted myself.',
    ],
    AlvieMoment.nearDeath: [
      'HR will want a word. Survive first.',
      'I approve one (1) more mistake.',
    ],
  };

  /// A line for [moment] at time [now] (seconds), or null if Alvie is on
  /// cooldown or has nothing fresh to say. [force] skips the cooldown for
  /// moments that must always be acknowledged (a gift, a pet).
  String? say(
    AlvieMoment moment,
    double now, {
    bool manager = false,
    bool force = false,
  }) {
    if (!force && now - _lastSpoke < cooldown) return null;
    final pool = [if (manager) ...?managerLines[moment], ...?lines[moment]];
    final fresh = pool.where((l) => !_recent.contains(l)).toList();
    if (fresh.isEmpty) return null;
    // Managers prefer their own material.
    final managerFresh = manager
        ? fresh
              .where((l) => managerLines[moment]?.contains(l) ?? false)
              .toList()
        : const <String>[];
    final choices = managerFresh.isNotEmpty && _rng.nextDouble() < 0.7
        ? managerFresh
        : fresh;
    final line = choices[_rng.nextInt(choices.length)];
    _recent.add(line);
    if (_recent.length > memory) _recent.removeAt(0);
    _lastSpoke = now;
    return line;
  }

  /// Forget the cooldown and recent lines (new run).
  void reset() {
    _recent.clear();
    _lastSpoke = -1e9;
  }
}

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'chapters.dart';
import 'daily_special.dart';
import 'employee_career.dart';
import 'motion.dart';
import 'save_manager.dart';
import 'shift_modifiers.dart';
import 'tuning.dart';

/// What kind of condiment decal a weapon leaves on a hit.
enum SplatStyle { ketchup, mustard, none }

/// The Greasy Gold weapon catalog.
enum Weapon {
  rustySixShooter(
    title: 'Rusty Six-Shooter',
    tagline: "Belonged to her daddy. Smells like his cologne and regret. Jams if you get greedy.",
    emoji: '🤠',
    cost: 0,
    cooldown: 0.09,
    flashColor: Color(0xFFFFCC66),
    splat: SplatStyle.ketchup,
    splatScale: 0.55,
    extraSplats: 0,
    knockback: 0.04,
    shake: 3,
    soundRate: 1.0,
    heatPerShot: 0.03,
    iconAsset: 'weapon_rusty_six_shooter',
    fireRating: 3,
    messRating: 2,
  ),
  ketchupCannon(
    title: 'The Ketchup Cannon',
    tagline: 'Boss destroyer. Every shot does double damage to bosses. Big splatters.',
    emoji: '🍅',
    cost: 120,
    cooldown: 0.15,
    flashColor: Color(0xFFFF331F),
    splat: SplatStyle.ketchup,
    splatScale: 1.5,
    extraSplats: 2,
    knockback: 0.07,
    shake: 7,
    soundRate: 0.72,
    heatPerShot: 0.03,
    iconAsset: 'weapon_ketchup_cannon',
    fireRating: 2,
    messRating: 5,
  ),
  mustardRepeater(
    title: 'Mustard Repeater',
    tagline: 'Crowd control. Every kill splashes mustard that slows the burgers around it. Precise, too.',
    emoji: '🌭',
    cost: 550,
    cooldown: 0.05,
    flashColor: Color(0xFFFFE01A),
    splat: SplatStyle.mustard,
    splatScale: 0.9,
    extraSplats: 1,
    knockback: 0.03,
    shake: 2,
    soundRate: 1.35,
    heatPerShot: 0.028,
    iconAsset: 'weapon_mustard_repeater',
    fireRating: 5,
    messRating: 3,
  ),
  goldenSpatula(
    title: 'The Golden Spatula',
    tagline: 'Heavy knockback. Every kill CLANGs the burgers closing in on you back down the road. Never clogs.',
    emoji: '🍳',
    cost: 1500,
    cooldown: 0.11,
    flashColor: Color(0xFFE6EBFF),
    splat: SplatStyle.none,
    splatScale: 0,
    extraSplats: 0,
    knockback: 0.20,
    shake: 5,
    soundRate: 1.0,
    heatPerShot: 0,
    iconAsset: 'weapon_golden_spatula',
    fireRating: 3,
    messRating: 1,
  ),

  // Earned in the extended story, never sold.
  relishScattergun(
    title: 'Relish Scattergun',
    tagline: 'Two for one. Every kill flings relish into the nearest burger and pops it too. Earned in Chapter 6.',
    emoji: '🥒',
    cost: 0,
    cooldown: 0.16,
    flashColor: Color(0xFF8CD448),
    splat: SplatStyle.mustard,
    splatScale: 0.8,
    extraSplats: 1,
    knockback: 0.05,
    shake: 4,
    soundRate: 0.9,
    heatPerShot: 0.035,
    iconAsset: 'weapon_relish_scattergun',
    fireRating: 2,
    messRating: 4,
    earnedBy: Chapter.grocery,
  ),
  secretSauceSprayer(
    title: 'Secret Sauce Sprayer',
    tagline: 'The forgiving one. Generous aim, a quick trigger, and it hardly ever clogs. Earned in Chapter 8.',
    emoji: '🧴',
    cost: 0,
    cooldown: 0.08,
    flashColor: Color(0xFFFF9A4A),
    splat: SplatStyle.ketchup,
    splatScale: 0.7,
    extraSplats: 1,
    knockback: 0.04,
    shake: 3,
    soundRate: 1.15,
    heatPerShot: 0.015,
    iconAsset: 'weapon_secret_sauce_sprayer',
    fireRating: 4,
    messRating: 3,
    earnedBy: Chapter.factory,
  );

  const Weapon({
    required this.title,
    required this.tagline,
    required this.emoji,
    required this.cost,
    required this.cooldown,
    required this.flashColor,
    required this.splat,
    required this.splatScale,
    required this.extraSplats,
    required this.knockback,
    required this.shake,
    required this.soundRate,
    required this.heatPerShot,
    required this.iconAsset,
    required this.fireRating,
    required this.messRating,
    this.earnedBy,
  });

  final String title;
  final String tagline;
  final String emoji;
  final int cost;
  final double cooldown;
  final Color flashColor;
  final SplatStyle splat;
  final double splatScale;
  final int extraSplats;
  final double knockback;
  final double shake;
  final double soundRate;

  /// How much one shot fills the clog meter (0 = never clogs).
  final double heatPerShot;
  final String? iconAsset;
  final int fireRating;
  final int messRating;

  /// Story weapons: free, and unlocked by clearing this chapter (never
  /// bought). Null for the shop's paid-in-gold weapons.
  final Chapter? earnedBy;

  bool get canClog => heatPerShot > 0;

  /// Heavy shots trade firing speed for damage against bosses.
  int get bossDamage => heavy ? 2 : 1;

  /// The Ketchup Cannon: double boss damage, and its heavy shot staggers
  /// a Double Bacon when it rips the foil.
  bool get heavy => this == Weapon.ketchupCannon;

  /// Extra aim forgiveness applies only to burgers, never hazards.
  double get burgerAimBonus => switch (this) {
    Weapon.rustySixShooter => 0,
    Weapon.ketchupCannon => 4,
    Weapon.mustardRepeater => 14,
    Weapon.goldenSpatula => 10,
    Weapon.relishScattergun => 6,
    Weapon.secretSauceSprayer => 12,
  };
}

/// Dumb local achievements.
enum Badge {
  noSaladsAllowed(
    'No Salads Allowed',
    'Score 300+ without shooting a single salad.',
    'badge_no_salads',
  ),
  burgerBrawler(
    'Burger Brawler',
    "Defeat the Manager's Special.",
    'badge_burger_brawler',
  ),
  managersBadge(
    "Manager's Badge",
    'Calm the Angry Customer without a single complaint.',
    'badge_manager',
  ),
  certifiedKetchupShaker(
    'Certified Ketchup Shaker',
    'Unclog a weapon in under 1.5 seconds. Tap like you mean it.',
    'badge_ketchup_shaker',
  ),
  catPetter(
    'Certified Cat Petter',
    'A secret. Alvie knows what you did.',
    'badge_cat_petter',
  ),
  perfectOrder(
    'Perfect Order',
    'A secret. They actually got it right.',
    'badge_perfect_order',
  );

  const Badge(this.title, this.requirement, this.asset);
  final String title;
  final String requirement;
  final String asset;
}

/// 100% free cosmetic hats, earned by doing dumb things. Zero pay-to-win.
enum Hat {
  paperCrown(
    'Paper Fast-Food Crown',
    'Survive 3 waves without shooting a salad.',
    'hat_paper_crown',
    'hat_icon_paper_crown',
  ),
  tinFoil(
    'Tin Foil Hat',
    'Survive a Hot Sauce Hallucination without taking damage.',
    'hat_tin_foil',
    'hat_icon_tin_foil',
  ),
  lettuceWig(
    'Soggy Lettuce Wig',
    'The Badge of Shame: shoot 5 salads total (or 3 in one run).',
    'hat_lettuce_wig',
    'hat_icon_lettuce_wig',
  );

  const Hat(this.title, this.requirement, this.asset, this.icon);
  final String title;
  final String requirement;
  final String asset; // drawn on Patty
  final String icon; // shop portrait
}

/// Free outfits for Patty, earned by playing (never bought).
///
/// Without outfit art an outfit is a color treatment on her sprite; drop in
/// `patty_idle_<id>.png` and `patty_shoot_<id>.png` to give one real clothes.
enum Outfit {
  classic('classic', 'Classic Duster', 'The original. Fringe included.', null),
  ranchHand('ranch', 'Ranch Hand', 'Blast 100 burgers.', Color(0xFF8FCB91)),
  sepiaSheriff(
    'sepiaSheriff',
    'Sepia Sheriff',
    'Reach Wave 5.',
    Color(0xFFE8C79A),
  ),
  wantedOutlaw('outlaw', 'Wanted Outlaw', 'Reach Wave 7.', Color(0xFFB0A4CF)),
  nightShiftDeputy(
    'night',
    'Night Shift Deputy',
    'Unlock the Night Shift.',
    Color(0xFF7898D1),
  ),
  ketchupApron(
    'ketchupApron',
    'Ketchup-Stained Apron',
    'Blast 500 burgers.',
    Color(0xFFFFB0A0),
  ),
  corporateCowgirl(
    'manager',
    'Corporate Cowgirl',
    'Earn Employee of the Month.',
    Color(0xFFFFD17A),
  ),
  lettuceTraitor(
    'salad',
    'Lettuce Traitor',
    'Find the Healthy Choices ending.',
    Color(0xFFB6E66B),
  ),
  accountingAccomplice(
    'accounting',
    'Accounting Accomplice',
    "Find Linda's supplier memo.",
    Color(0xFFD7A6C6),
  ),
  goldenHour(
    'goldenHour',
    'Golden Hour Duster',
    'Catch the Golden Bun.',
    Color(0xFFFFE08A),
  ),
  // The extended story: one per new place, for clearing its chapter.
  vacation(
    'vacation',
    'Questionable Vacation',
    'Clear Chapter 5 (the Motel).',
    Color(0xFF8FE0F0),
  ),
  groceryEmployee(
    'grocer',
    'Grocery Store Employee',
    'Clear Chapter 6 (the Grocery Store).',
    Color(0xFFFF9C8A),
  ),
  investigator(
    'investigator',
    'Classified Investigator',
    'Clear Chapter 7 (Area 57).',
    Color(0xFF9FB4A0),
  ),
  factoryWorker(
    'factory',
    'Factory Worker',
    'Clear Chapter 8 (the Burger Factory).',
    Color(0xFFFFC266),
  ),
  corporateExecutive(
    'executive',
    'Corporate Executive',
    'Clear Chapter 9 (Corporate Headquarters).',
    Color(0xFFA7B0D8),
  ),
  // Not listed anywhere until Chapter 10 is reached.
  zeroGDeputy('zerog', 'Zero-G Deputy', 'Clear Chapter 10.', Color(0xFFC4ECFF));

  /// Kept off every list until its chapter is reached (no spoilers).
  bool get secret => this == zeroGDeputy;

  const Outfit(this.id, this.title, this.requirement, this.tint);

  /// Saved id (also the art suffix). Never rename.
  final String id;
  final String title;
  final String requirement;

  /// Color treatment on Patty's sprite (null = none).
  final Color? tint;
}

/// Something for the three tiny aliens to wear, earned in the extended
/// story (one per new place). Drawn over their unchanged sprites. Free.
enum AlienAccessory {
  none('none', 'Nothing', 'As they arrived.', null),
  poolFloatie(
    'floatie',
    'Pool Floatie',
    'Clear Chapter 5. The little one never took it off.',
    Chapter.motel,
  ),
  nameTag(
    'nametag',
    'Name Tags',
    'Clear Chapter 6. "HELLO MY NAME IS: ?"',
    Chapter.grocery,
  ),
  shades(
    'shades',
    'Tiny Sunglasses',
    'Clear Chapter 7. Classified.',
    Chapter.area57,
  ),
  hardHat(
    'hardhat',
    'Hard Hats',
    'Clear Chapter 8. Safety first. Eventually.',
    Chapter.factory,
  ),
  necktie(
    'necktie',
    'Neckties',
    'Clear Chapter 9. They have a seat on the board now.',
    Chapter.corporate,
  ),
  fishbowl(
    'fishbowl',
    'Fishbowl Helmets',
    'Clear Chapter 10. Pressurized. Mostly.',
    Chapter.mothership,
  );

  const AlienAccessory(this.id, this.title, this.requirement, this.earnedBy);

  /// Saved id. Never rename.
  final String id;
  final String title;
  final String requirement;
  final Chapter? earnedBy;
}

/// Absurd lifetime stats for the Employee of the Month wall.
enum Stat {
  burgersBlasted('Burgers Blasted'),
  saladsShot('Salads Disrespected'),
  bottlesShaken('Bottles Unclogged'),
  ranchWiped('Ranch Globs Wiped'),
  propsDestroyed('Property Destroyed');

  const Stat(this.label);
  final String label;
}

/// Everything saved on the device, via SharedPreferences. 100% offline.
/// How hard a shift is (Settings > Difficulty). Locked in when a run
/// starts. Every story scene, ending and unlock is the same on all three:
/// only the pressure changes. Tuned with the realistic-player bot
/// (docs/DIFFICULTY.md).
enum Difficulty {
  /// Fewer, slower, bigger burgers; five hats; gentler bosses; longer
  /// breathers between special events.
  casual(
    'casual',
    'Casual',
    'Fewer, slower, bigger burgers. Five hats. For the story.',
    spawn: 1.45,
    speed: 0.8,
    size: 1.15,
    extraHats: 2,
    bossHp: 0.65,
    customerThrows: 7,
    complaintsPerHat: 8,
    eventGap: 1.6,
    maxTargets: 5,
    specials: 0.7,
    bossRefill: true,
  ),

  /// The intended game: fair for a first-time player with real reactions.
  classic(
    'classic',
    'Classic',
    'The intended shift. Three hats.',
    spawn: 1,
    speed: 1,
    size: 1,
    extraHats: 0,
    bossHp: 1,
    customerThrows: 0,
    complaintsPerHat: 0,
    eventGap: 1,
    maxTargets: 6,
    specials: 1,
    bossRefill: true,
  ),

  /// Harder through patterns, not speed: more Double Bacons, salads and
  /// specials mixed in, tougher bosses, less patience per hat.
  outlaw(
    'outlaw',
    'Outlaw',
    'More tricks, tougher bosses, same speed. For the sharp-eyed.',
    spawn: 0.92,
    speed: 1,
    size: 1,
    extraHats: 0,
    bossHp: 1.25,
    customerThrows: 12,
    complaintsPerHat: 5,
    eventGap: 0.8,
    maxTargets: 8,
    specials: 1.4,
    bossRefill: false,
  );

  const Difficulty(
    this.id,
    this.label,
    this.blurb, {
    required this.spawn,
    required this.speed,
    required this.size,
    required this.extraHats,
    required this.bossHp,
    required this.customerThrows,
    required this.complaintsPerHat,
    required this.eventGap,
    required this.maxTargets,
    required this.specials,
    required this.bossRefill,
  });
  final String id, label, blurb;

  /// Spawn-interval multiplier (>1 = fewer burgers).
  final double spawn;

  /// Burger speed multiplier.
  final double speed;

  /// Target size multiplier (burgers, salads, specials and thrown things).
  final double size;
  final int extraHats;
  final double bossHp;

  /// The Angry Customer's throws and complaints per hat (0 = Classic's).
  final int customerThrows, complaintsPerHat;

  /// Multiplier on the quiet gap between special events.
  final double eventGap;

  /// Most live targets on screen in a regular wave.
  final int maxTargets;

  /// Multiplier on the chance of specials (ranch, ghost peppers, slider
  /// boxes) and Outlaw's extra Double Bacons.
  final double specials;

  /// Clearing a boss (or the Angry Customer) before Wave 10 gives back
  /// one lost hat: the breather after each demanding fight.
  final bool bossRefill;

  static Difficulty fromId(String? id) =>
      values.firstWhere((d) => d.id == id, orElse: () => classic);
}

class GameData extends ChangeNotifier {
  GameData._(this.save) : _prefs = save.prefs {
    _readAll();
  }

  /// (Re)loads everything from disk through the type-safe [SaveManager].
  void _readAll() {
    highScore = save.getInt(_kHighScore);
    greasyGold = save.greasyGold;
    final unlockedNames = save.getStringList(_kUnlocked);
    unlocked = {
      Weapon.rustySixShooter,
      ...Weapon.values.where((w) => unlockedNames.contains(w.name)),
    };
    final equippedName = save.getString(_kEquipped);
    final cleared = save.getStringList(SaveManager.kChaptersCleared);
    equipped = Weapon.values.firstWhere(
      (w) =>
          w.name == equippedName &&
          (unlocked.contains(w) ||
              (w.earnedBy != null && cleared.contains(w.earnedBy!.name))),
      orElse: () => Weapon.rustySixShooter,
    );
    final badgeNames = save.unlockedAchievements;
    badges = Badge.values.where((b) => badgeNames.contains(b.name)).toSet();
    _musicVolume = save.banjoVolume;
    _sfxVolume = save.splatVolume;
    _voiceVolume = save.getDouble(_kVoice, fallback: 1).clamp(0.0, 1.0);
    _haptics = save.phoneJiggle;
    _noShakeMode = save.noShakeMode;
    hasSeenIntro = save.hasSeenIntro;
    hasCompletedTutorial = save.hasCompletedTutorial;
    hasUnlockedNightShift = save.hasUnlockedNightShift;
    final hatNames = save.unlockedHats;
    unlockedHats = Hat.values.where((h) => hatNames.contains(h.name)).toSet();
    final hatName = save.equippedHat;
    equippedHat = Hat.values
        .where((h) => h.name == hatName && unlockedHats.contains(h))
        .firstOrNull;
    highestWave = save.getInt(_kHighestWave);
    chapterReached =
        Chapter.byNumber(
          save.getInt(SaveManager.kChapterReached, fallback: 1),
        ) ??
        Chapter.values.first;
    final clearedNames = save.getStringList(SaveManager.kChaptersCleared);
    chaptersCleared = Chapter.values
        .where((c) => clearedNames.contains(c.name))
        .toSet();
    runsCompleted = save.completedRuns;
    ratePromptDone = save.getBool(_kRatePrompt);
    catPetRewarded = save.getBool(_kCatPet);
    alvieCrowned = save.getBool(_kAlvieCrown);
    endingsSeen = save.unlockedEndings.toSet();
    activeModifiers = ShiftModifier.parse(save.activeModifiers);
    final outfitNames = save.unlockedOutfits;
    unlockedOutfits = {
      Outfit.classic,
      ...Outfit.values.where((o) => outfitNames.contains(o.id)),
    };
    equippedOutfit = Outfit.values.firstWhere(
      (o) => o.id == save.equippedOutfit && unlockedOutfits.contains(o),
      orElse: () => Outfit.classic,
    );
    _shakeScale = save.screenShakeScale;
    // Until the player chooses, follow the phone's own Reduce Motion /
    // Remove Animations setting for both.
    final os = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures;
    final osCalm = os.reduceMotion || os.disableAnimations;
    _reducedFlashing = save.prefs.containsKey(SaveManager.kReducedFlashing)
        ? save.reducedFlashing
        : osCalm;
    // High Visibility follows the phone's High Contrast setting until set.
    _highVisibility = save.prefs.containsKey(SaveManager.kHighVisibility)
        ? save.highVisibility
        : os.highContrast;
    MotionPrefs.reduced = save.prefs.containsKey(SaveManager.kReducedMotion)
        ? save.reducedMotion
        : osCalm;
    _stats.clear();
    for (final s in Stat.values) {
      _stats[s] = save.getInt(_statKey(s));
    }
  }

  // Daily challenge: stable per installation and local calendar date.
  static const _dailySeed = 'yp.dailyInstallSeed';
  static const _dailySpec = 'yp.dailySpecDate';
  static const _dailyProgress = 'yp.dailyProgress';
  static const _dailyKind = 'yp.dailyKind';
  static const _dailyGoal = 'yp.dailyGoal';
  static const _dailyReward = 'yp.dailyReward';

  void ensureDailyChallenge() {
    save.refreshDailyChallenge(DateTime.now());
    if (save.getString(_dailySpec) == save.dailyChallengeDate) return;
    var seed = save.getInt(_dailySeed);
    if (seed == 0) {
      seed = 1 + math.Random.secure().nextInt(0x3fffffff);
      save.setInt(_dailySeed, seed);
    }
    final day = int.parse(save.dailyChallengeDate.replaceAll('-', ''));
    final rng = math.Random(seed ^ day);
    final previous = save.getInt(_dailyKind, fallback: -1);
    // Kinds 0-4 build up over the day; 5+ are single-run Daily Specials.
    final kinds = _cumulativeDailyKinds + DailySpecial.values.length;
    var kind = rng.nextInt(kinds);
    if (kind == previous) kind = (kind + 1 + rng.nextInt(kinds - 1)) % kinds;
    final goal = switch (kind) {
      0 => 20 + rng.nextInt(61),
      1 => 2 + rng.nextInt(4),
      2 => 1 + rng.nextInt(4),
      3 => 3 + rng.nextInt(4),
      4 => 500 + 100 * rng.nextInt(16),
      _ => 1,
    };
    save.setInt(_dailyKind, kind);
    save.setInt(_dailyGoal, goal);
    save.setInt(
      _dailyReward,
      kind >= _cumulativeDailyKinds
          ? DailySpecial.reward
          : (goal * const [2, 20, 45, 20, 0][kind] +
                    (kind == 4 ? goal ~/ 10 : 0))
                .clamp(50, 200)
                .toInt(),
    );
    save.setInt(_dailyProgress, 0);
    save.setString(_dailySpec, save.dailyChallengeDate);
  }

  int get dailyGoal => save.getInt(_dailyGoal);
  int get dailyProgress => save.getInt(_dailyProgress);
  int get dailyReward => save.getInt(_dailyReward);
  static const _cumulativeDailyKinds = 5;

  bool get dailyClaimed {
    ensureDailyChallenge();
    return save.dailyChallengeClaimed;
  }

  bool get dailyComplete => dailyGoal > 0 && dailyProgress >= dailyGoal;

  /// Today's single-run special, or null for a build-up-over-the-day goal.
  DailySpecial? get dailySpecial {
    ensureDailyChallenge();
    final k = save.getInt(_dailyKind) - _cumulativeDailyKinds;
    return k >= 0 && k < DailySpecial.values.length
        ? DailySpecial.values[k]
        : null;
  }

  String get dailyTitle =>
      dailySpecial?.title ??
      switch (save.getInt(_dailyKind)) {
        0 => 'THE BURGER RUSH',
        1 => 'RANCH PATROL',
        2 => 'DOUBLE SHIFT',
        3 => 'THE LONG HAUL',
        _ => 'HIGH ROLLER',
      };

  String get dailyDescription =>
      dailySpecial?.description ??
      switch (save.getInt(_dailyKind)) {
        0 => 'Blast $dailyGoal burgers today.',
        1 => 'Wipe $dailyGoal ranch globs today.',
        2 => 'Complete $dailyGoal runs today.',
        3 => 'Reach Wave $dailyGoal.',
        _ => 'Score $dailyGoal points in one run.',
      };

  /// A single-run special was met during a run: ready to claim.
  void completeDailySpecial() {
    if (dailySpecial == null || dailyClaimed) return;
    save.setInt(_dailyProgress, dailyGoal);
    notifyListeners();
  }

  void _advanceDaily(int kind, int amount, {bool best = false}) {
    ensureDailyChallenge();
    if (dailyClaimed || save.getInt(_dailyKind) != kind) return;
    final next = best
        ? math.max(dailyProgress, amount)
        : dailyProgress + amount;
    save.setInt(_dailyProgress, math.min(dailyGoal, next));
  }

  bool claimDailyReward() {
    ensureDailyChallenge();
    if (dailyClaimed || dailyGoal <= 0 || dailyProgress < dailyGoal) {
      return false;
    }
    save.dailyChallengeClaimed = true;
    addGold(dailyReward);
    notifyListeners();
    return true;
  }

  // MARK: Lifetime stats

  int stat(Stat s) => _stats[s] ?? 0;

  void bump(Stat s, [int by = 1]) {
    if (s == Stat.burgersBlasted) _advanceDaily(0, by);
    if (s == Stat.ranchWiped) _advanceDaily(1, by);
    _stats[s] = stat(s) + by;
    _prefs.setInt(_statKey(s), _stats[s]!);
  }

  void recordWave(int wave) {
    _advanceDaily(3, wave, best: true);
    if (wave <= highestWave) return;
    highestWave = wave;
    _prefs.setInt(_kHighestWave, wave);
  }

  /// Counts a completed run; returns the new total.
  int completeRun() {
    _advanceDaily(2, 1);
    runsCompleted += 1;
    _prefs.setInt(_kRuns, runsCompleted);
    return runsCompleted;
  }

  void markRatePromptDone() {
    ratePromptDone = true;
    _prefs.setBool(_kRatePrompt, true);
  }

  void crownAlvie() {
    alvieCrowned = true;
    _prefs.setBool(_kAlvieCrown, true);
    notifyListeners();
  }

  void markEndingSeen(String name) {
    save.discover('ending.$name');
    if (!endingsSeen.add(name)) return;
    _prefs.setStringList(_kEndings, endingsSeen.toList());
    notifyListeners();
  }

  void markCatPetRewarded() {
    catPetRewarded = true;
    _prefs.setBool(_kCatPet, true);
  }

  void addGold(int amount) {
    greasyGold += amount;
    _prefs.setInt(_kGold, greasyGold);
    notifyListeners();
  }

  // MARK: Hats

  bool unlockHat(Hat hat) {
    if (unlockedHats.contains(hat)) return false;
    unlockedHats.add(hat);
    _prefs.setStringList(_kHats, unlockedHats.map((h) => h.name).toList());
    notifyListeners();
    return true;
  }

  /// Equip a hat, or `null` for Patty's classic cowboy hat.
  void equipHat(Hat? hat) {
    if (hat != null && !unlockedHats.contains(hat)) return;
    equippedHat = hat;
    if (hat == null) {
      _prefs.remove(_kEquippedHat);
    } else {
      _prefs.setString(_kEquippedHat, hat.name);
    }
    notifyListeners();
  }

  static Future<GameData> load() async {
    final save = await SaveManager.load();
    save.refreshDailyChallenge(DateTime.now());
    return GameData._(save);
  }

  /// Type-safe, versioned access to everything on disk.
  final SaveManager save;
  final SharedPreferences _prefs;

  static const _kHighScore = 'yp.highScore';
  static const _kGold = 'yp.greasyGold';
  static const _kUnlocked = 'yp.unlockedWeapons';
  static const _kEquipped = 'yp.equippedWeapon';
  static const _kBadges = 'yp.badges';
  static const _kMusic = 'yp.musicVolume';
  static const _kSfx = 'yp.sfxVolume';
  static const _kVoice = 'yp.voiceVolume';
  static const _kHaptics = 'yp.haptics';
  static const _kNoShake = 'yp.noShakeMode';
  static const _kSeenIntro = 'yp.hasSeenIntro';
  static const _kTutorial = 'yp.hasCompletedTutorial';
  static const _kNightShift = 'yp.hasUnlockedNightShift';
  static const _kHats = 'yp.unlockedHats';
  static const _kEquippedHat = 'yp.equippedHat';
  static const _kHighestWave = 'yp.highestWave';
  static const _kRuns = 'yp.runsCompleted';
  static const _kRatePrompt = 'yp.ratePromptDone';
  static const _kCatPet = 'yp.catPetRewarded';
  static const _kAlvieCrown = 'yp.alvieCrowned';
  static const _kEndings = 'yp.endingsSeen';
  static String _statKey(Stat s) => 'yp.stat.${s.name}';

  late int highScore;
  late int greasyGold;
  late Set<Weapon> unlocked;
  late Weapon equipped;
  late Set<Badge> badges;
  late bool hasSeenIntro;
  late bool hasCompletedTutorial;
  late bool hasUnlockedNightShift;
  late Set<Hat> unlockedHats;
  Hat? equippedHat;
  late int highestWave;
  late int runsCompleted;

  /// The furthest story chapter reached: every chapter up to it can be
  /// started (or replayed) from the chapter menu. Never goes back down.
  late Chapter chapterReached;

  /// Chapters whose last wave has been beaten (a check mark on the map).
  late Set<Chapter> chaptersCleared;

  List<Chapter> get unlockedChapters =>
      Chapter.values.where((c) => c.index <= chapterReached.index).toList();

  /// The extended story is open once the original ending has been seen.
  bool get storyContinues => chapterReached.isExpansion;

  /// Reaching a chapter's first wave unlocks it for good (a checkpoint).
  /// Returns true the first time.
  bool reachChapter(Chapter c) {
    if (c.index <= chapterReached.index) return false;
    chapterReached = c;
    save.setInt(SaveManager.kChapterReached, c.number);
    notifyListeners();
    return true;
  }

  /// A chapter's last wave beaten. Returns true the first time.
  bool clearChapter(Chapter c) {
    if (!chaptersCleared.add(c)) return false;
    save.setStringList(
      SaveManager.kChaptersCleared,
      chaptersCleared.map((x) => x.name),
    );
    notifyListeners();
    return true;
  }

  /// The first shift is deliberately small: burgers, one salad, a death
  /// receipt. Everything else (encounters, hazards, the speaker gamble,
  /// the Handbook, shift modifiers) arrives once they've laughed once.
  bool get firstShiftDone => runsCompleted >= 1;
  late bool ratePromptDone;
  late bool catPetRewarded;

  /// Alvie owns the franchise now (secret ending): a tiny golden crown, forever.
  late bool alvieCrowned;

  /// Which endings have been watched (by name), for REPLAY in Settings.
  late Set<String> endingsSeen;

  /// Shift modifiers picked on the title screen for the next run.
  late Set<ShiftModifier> activeModifiers;

  void toggleModifier(ShiftModifier m) {
    if (!activeModifiers.remove(m)) activeModifiers.add(m);
    save.activeModifiers = activeModifiers.map((e) => e.name).toList();
    notifyListeners();
  }

  void clearModifiers() {
    activeModifiers.clear();
    save.activeModifiers = const [];
    notifyListeners();
  }

  /// Best score for a modifier combination (0 if never played).
  int bestFor(Set<ShiftModifier> mods) =>
      save.modifierHighScores[ShiftModifier.keyFor(mods)] ?? 0;

  late Set<Outfit> unlockedOutfits;
  late Outfit equippedOutfit;

  /// Returns true only the first time.
  bool unlockOutfit(Outfit outfit) {
    if (!unlockedOutfits.add(outfit)) return false;
    save.unlockedOutfits = unlockedOutfits
        .where((o) => o != Outfit.classic)
        .map((o) => o.id)
        .toList();
    notifyListeners();
    return true;
  }

  static const _kAccessory = 'yp.alienAccessory';

  bool accessoryEarned(AlienAccessory a) =>
      a.earnedBy == null || chaptersCleared.contains(a.earnedBy);

  /// What the tiny aliens are wearing (only ever an earned one).
  AlienAccessory get alienAccessory {
    final id = save.getString(_kAccessory);
    return AlienAccessory.values.firstWhere(
      (a) => a.id == id && accessoryEarned(a),
      orElse: () => AlienAccessory.none,
    );
  }

  void equipAccessory(AlienAccessory a) {
    if (!accessoryEarned(a)) return;
    save.setString(_kAccessory, a.id);
    notifyListeners();
  }

  void equipOutfit(Outfit outfit) {
    if (!unlockedOutfits.contains(outfit)) return;
    equippedOutfit = outfit;
    save.equippedOutfit = outfit == Outfit.classic ? null : outfit.id;
    notifyListeners();
  }

  /// Whether the milestone for [o] has been reached.
  bool outfitEarned(Outfit o) {
    final found = save.handbookDiscoveries;
    return switch (o) {
      Outfit.classic => true,
      Outfit.ranchHand => stat(Stat.burgersBlasted) >= 100,
      Outfit.sepiaSheriff => highestWave >= 5,
      Outfit.wantedOutlaw => highestWave >= 7,
      Outfit.nightShiftDeputy => hasUnlockedNightShift,
      Outfit.ketchupApron => stat(Stat.burgersBlasted) >= 500,
      Outfit.corporateCowgirl => found.contains('award.employee_month'),
      Outfit.lettuceTraitor => endingsSeen.contains('healthy'),
      Outfit.accountingAccomplice => found.contains('document.supplier_memo'),
      Outfit.goldenHour => found.contains('event.golden_bun_caught'),
      Outfit.vacation => chaptersCleared.contains(Chapter.motel),
      Outfit.groceryEmployee => chaptersCleared.contains(Chapter.grocery),
      Outfit.investigator => chaptersCleared.contains(Chapter.area57),
      Outfit.factoryWorker => chaptersCleared.contains(Chapter.factory),
      Outfit.corporateExecutive => chaptersCleared.contains(Chapter.corporate),
      Outfit.zeroGDeputy => chaptersCleared.contains(Chapter.mothership),
    };
  }

  /// Unlocks every outfit whose milestone is met; returns the new ones.
  List<Outfit> checkOutfits() => [
    for (final o in Outfit.values)
      if (outfitEarned(o) && unlockOutfit(o)) o,
  ];

  final Map<Stat, int> _stats = {};

  late double _musicVolume;
  late double _sfxVolume;
  late double _voiceVolume;
  late bool _haptics;
  late bool _noShakeMode;

  double get musicVolume => _musicVolume;
  double get sfxVolume => _sfxVolume;

  /// Spoken lines (Patty, Alvie, Karen, Linda), separate from effects.
  double get voiceVolume => _voiceVolume;
  bool get haptics => _haptics;
  bool get noShakeMode => _noShakeMode;

  set musicVolume(double value) {
    _musicVolume = value.clamp(0.0, 1.0);
    _prefs.setDouble(_kMusic, _musicVolume);
    notifyListeners();
  }

  set sfxVolume(double value) {
    _sfxVolume = value.clamp(0.0, 1.0);
    _prefs.setDouble(_kSfx, _sfxVolume);
    notifyListeners();
  }

  set voiceVolume(double value) {
    _voiceVolume = value.clamp(0.0, 1.0);
    _prefs.setDouble(_kVoice, _voiceVolume);
    notifyListeners();
  }

  set haptics(bool value) {
    _haptics = value;
    _prefs.setBool(_kHaptics, value);
    notifyListeners();
  }

  set noShakeMode(bool value) {
    _noShakeMode = value;
    _prefs.setBool(_kNoShake, value);
    notifyListeners();
  }

  late double _shakeScale;
  late bool _reducedFlashing;
  late bool _highVisibility;

  /// Bold outlines on burgers (warm) and salads (green), and the scenery
  /// sits further back. Looks only: the game plays exactly the same.
  bool get highVisibility => _highVisibility;
  set highVisibility(bool value) {
    _highVisibility = value;
    save.highVisibility = value;
    notifyListeners();
  }

  /// Screen shake strength, 0 (off) to 1 (full).
  double get screenShakeScale => _shakeScale;
  set screenShakeScale(double value) {
    _shakeScale = value.clamp(0.0, 1.0);
    save.screenShakeScale = _shakeScale;
    notifyListeners();
  }

  /// Settings > Difficulty (takes effect on the next shift).
  Difficulty get difficulty => Difficulty.fromId(save.difficulty);
  set difficulty(Difficulty value) {
    save.difficulty = value.id;
    notifyListeners();
  }

  /// Softer hit flashes and no FEVER-DREAM strobe.
  bool get reducedFlashing => _reducedFlashing;
  set reducedFlashing(bool value) {
    _reducedFlashing = value;
    save.reducedFlashing = value;
    notifyListeners();
  }

  /// Calmer idle animation: breathing, bobbing and wobbles are toned down.
  bool get reducedMotion => MotionPrefs.reduced;
  set reducedMotion(bool value) {
    MotionPrefs.reduced = value;
    save.reducedMotion = value;
    notifyListeners();
  }

  /// Settings > Reset All Progress (after the player confirms). Keeps settings.
  Future<void> resetAllProgress() async {
    await save.resetAllProgress();
    _readAll();
    notifyListeners();
  }

  void markIntroSeen() {
    hasSeenIntro = true;
    _prefs.setBool(_kSeenIntro, true);
  }

  void markTutorialComplete() {
    hasCompletedTutorial = true;
    _prefs.setBool(_kTutorial, true);
  }

  void unlockNightShift() {
    hasUnlockedNightShift = true;
    _prefs.setBool(_kNightShift, true);
    notifyListeners();
  }

  /// Banks a finished run. Returns true on a new high score.
  String get employeeRank => EmployeeCareer.rank(stat(Stat.burgersBlasted));

  /// One short line for the receipt: the closest thing still to earn, from
  /// what already exists (weapons, outfits, career ranks). Null when there is
  /// nothing measurable left. A weapon the player can already afford wins,
  /// so gold never sits unspent without the game saying so.
  String? nextGoal() {
    final burgers = stat(Stat.burgersBlasted);
    final goals = <(double, String)>[];
    for (final w in Weapon.values) {
      // Story weapons are earned by clearing a chapter, never bought.
      if (w.earnedBy != null || isUnlocked(w)) continue;
      if (greasyGold >= w.cost) {
        return '${w.title.toUpperCase()}: AFFORDABLE NOW';
      }
      goals.add((
        greasyGold / w.cost,
        '${w.title.toUpperCase()}: ${w.cost - greasyGold} GOLD TO GO',
      ));
      break; // only the cheapest one still locked
    }
    final next = EmployeeCareer.nextRank(burgers);
    if (next != null) {
      goals.add((
        burgers / next.$1,
        '${next.$2} IN ${next.$1 - burgers} BURGERS',
      ));
    }
    for (final (o, target, have, unit) in [
      (Outfit.ranchHand, 100, burgers, 'BURGERS'),
      (Outfit.ketchupApron, 500, burgers, 'BURGERS'),
    ]) {
      if (unlockedOutfits.contains(o) || have >= target) continue;
      goals.add((
        have / target,
        '${o.title.toUpperCase()} OUTFIT IN ${target - have} $unit',
      ));
    }
    for (final (o, w) in [(Outfit.sepiaSheriff, 5), (Outfit.wantedOutlaw, 7)]) {
      if (unlockedOutfits.contains(o) || highestWave >= w) continue;
      goals.add((highestWave / w, 'WAVE $w UNLOCKS ${o.title.toUpperCase()}'));
    }
    if (goals.isEmpty) return null;
    goals.sort((a, b) => b.$1.compareTo(a.$1));
    return goals.first.$2;
  }

  String get lastEmployeeReview =>
      save.getString('yp.lastEmployeeReview') ?? 'NO REVIEW YET';

  static const _kRoughShifts = 'yp.roughShifts';

  /// Runs in a row that ended before Wave 7.
  int get roughShifts => save.getInt(_kRoughShifts);

  /// 0..1: how much the rough-patch assist eases Waves 1-6 next run. It
  /// starts after [Tuning.roughPatchAfter] rough runs in a row and is off
  /// again as soon as a run reaches [Tuning.roughPatchClearWave].
  double get roughPatchAssist =>
      ((roughShifts - Tuning.roughPatchAfter + 1) / Tuning.roughPatchRamp)
          .clamp(0.0, 1.0);

  bool recordRun({required int score, required int gold, int wave = 0}) {
    save.setInt(
      _kRoughShifts,
      wave >= Tuning.roughPatchClearWave ? 0 : roughShifts + 1,
    );
    save.setString('yp.lastEmployeeReview', EmployeeCareer.review(score, wave));
    _advanceDaily(4, score, best: true);
    save.recordShiftScore(wave > 10 ? 'night' : 'day', score);
    greasyGold += gold < 0 ? 0 : gold;
    _prefs.setInt(_kGold, greasyGold);
    final isNew = score > highScore;
    if (isNew) {
      highScore = score;
      _prefs.setInt(_kHighScore, highScore);
    }
    notifyListeners();
    return isNew;
  }

  bool isUnlocked(Weapon weapon) =>
      unlocked.contains(weapon) ||
      (weapon.earnedBy != null && chaptersCleared.contains(weapon.earnedBy));
  bool canAfford(Weapon weapon) => greasyGold >= weapon.cost;

  /// Buys (if needed) and equips. Returns false if the player is broke.
  bool purchase(Weapon weapon) {
    // Story weapons are earned, never sold.
    if (weapon.earnedBy != null && !isUnlocked(weapon)) return false;
    if (!isUnlocked(weapon)) {
      if (!canAfford(weapon)) return false;
      greasyGold -= weapon.cost;
      unlocked.add(weapon);
      _prefs.setInt(_kGold, greasyGold);
      _prefs.setStringList(_kUnlocked, unlocked.map((w) => w.name).toList());
    }
    equip(weapon);
    return true;
  }

  void equip(Weapon weapon) {
    if (!isUnlocked(weapon)) return;
    equipped = weapon;
    _prefs.setString(_kEquipped, weapon.name);
    notifyListeners();
  }

  /// Unlocks a badge. Returns true only the first time.
  bool unlockBadge(Badge badge) {
    if (badges.contains(badge)) return false;
    badges.add(badge);
    _prefs.setStringList(_kBadges, badges.map((b) => b.name).toList());
    notifyListeners();
    return true;
  }

  @visibleForTesting
  static Future<GameData> forTest() => load();
}

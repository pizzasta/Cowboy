import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    heatPerShot: 0.05,
    iconAsset: null,
    fireRating: 3,
    messRating: 2,
  ),
  ketchupCannon(
    title: 'The Ketchup Cannon',
    tagline:
        'Massive red splatters on every hit. Clogs. Shake it like you mean it.',
    emoji: '🍅',
    cost: 50,
    cooldown: 0.15,
    flashColor: Color(0xFFFF331F),
    splat: SplatStyle.ketchup,
    splatScale: 1.5,
    extraSplats: 2,
    knockback: 0.07,
    shake: 7,
    soundRate: 0.72,
    heatPerShot: 0.09,
    iconAsset: 'weapon_ketchup_cannon',
    fireRating: 2,
    messRating: 5,
  ),
  mustardRepeater(
    title: 'Mustard Repeater',
    tagline: 'Bright yellow. Fires fast. Pairs with nothing. Clogs eventually.',
    emoji: '🌭',
    cost: 120,
    cooldown: 0.05,
    flashColor: Color(0xFFFFE01A),
    splat: SplatStyle.mustard,
    splatScale: 0.9,
    extraSplats: 1,
    knockback: 0.03,
    shake: 2,
    soundRate: 1.35,
    heatPerShot: 0.045,
    iconAsset: 'weapon_mustard_repeater',
    fireRating: 5,
    messRating: 3,
  ),
  goldenSpatula(
    title: 'The Golden Spatula',
    tagline: 'Not technically a firearm. Burgers leave the county. CLANG. Never clogs.',
    emoji: '🍳',
    cost: 250,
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

  bool get canClog => heatPerShot > 0;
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
    'Unclog a weapon by physically shaking your phone.',
    'badge_ketchup_shaker',
  );

  const Badge(this.title, this.requirement, this.asset);
  final String title;
  final String requirement;
  final String asset;
}

/// Everything saved on the device, via SharedPreferences. 100% offline.
class GameData extends ChangeNotifier {
  GameData._(this._prefs) {
    highScore = _prefs.getInt(_kHighScore) ?? 0;
    greasyGold = _prefs.getInt(_kGold) ?? 0;
    final unlockedNames = _prefs.getStringList(_kUnlocked) ?? const <String>[];
    unlocked = {
      Weapon.rustySixShooter,
      ...Weapon.values.where((w) => unlockedNames.contains(w.name)),
    };
    final equippedName = _prefs.getString(_kEquipped);
    equipped = Weapon.values.firstWhere(
      (w) => w.name == equippedName && unlocked.contains(w),
      orElse: () => Weapon.rustySixShooter,
    );
    final badgeNames = _prefs.getStringList(_kBadges) ?? const <String>[];
    badges = Badge.values.where((b) => badgeNames.contains(b.name)).toSet();
    _musicVolume = _prefs.getDouble(_kMusic) ?? 0.6;
    _sfxVolume = _prefs.getDouble(_kSfx) ?? 1.0;
    _haptics = _prefs.getBool(_kHaptics) ?? true;
    _noShakeMode = _prefs.getBool(_kNoShake) ?? false;
    hasSeenIntro = _prefs.getBool(_kSeenIntro) ?? false;
    hasCompletedTutorial = _prefs.getBool(_kTutorial) ?? false;
    hasUnlockedNightShift = _prefs.getBool(_kNightShift) ?? false;
  }

  static Future<GameData> load() async =>
      GameData._(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  static const _kHighScore = 'yp.highScore';
  static const _kGold = 'yp.greasyGold';
  static const _kUnlocked = 'yp.unlockedWeapons';
  static const _kEquipped = 'yp.equippedWeapon';
  static const _kBadges = 'yp.badges';
  static const _kMusic = 'yp.musicVolume';
  static const _kSfx = 'yp.sfxVolume';
  static const _kHaptics = 'yp.haptics';
  static const _kNoShake = 'yp.noShakeMode';
  static const _kSeenIntro = 'yp.hasSeenIntro';
  static const _kTutorial = 'yp.hasCompletedTutorial';
  static const _kNightShift = 'yp.hasUnlockedNightShift';

  late int highScore;
  late int greasyGold;
  late Set<Weapon> unlocked;
  late Weapon equipped;
  late Set<Badge> badges;
  late bool hasSeenIntro;
  late bool hasCompletedTutorial;
  late bool hasUnlockedNightShift;

  late double _musicVolume;
  late double _sfxVolume;
  late bool _haptics;
  late bool _noShakeMode;

  double get musicVolume => _musicVolume;
  double get sfxVolume => _sfxVolume;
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
  bool recordRun({required int score, required int gold}) {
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

  bool isUnlocked(Weapon weapon) => unlocked.contains(weapon);
  bool canAfford(Weapon weapon) => greasyGold >= weapon.cost;

  /// Buys (if needed) and equips. Returns false if the player is broke.
  bool purchase(Weapon weapon) {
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

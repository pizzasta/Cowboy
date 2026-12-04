import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'chapters.dart';

/// The one place that touches SharedPreferences. 100% offline, on-device only.
///
/// Non-destructive by design:
/// - every key that shipped before keeps its exact name and type
///   (`yp.hasSeenIntro`, `yp.endingsSeen`, `yp.unlockedHats`, ...);
/// - every read is type-checked and falls back to a safe default, so a
///   corrupted or hand-edited value can never crash the game;
/// - [migrate] upgrades older saves in place without dropping anything.
class SaveManager {
  SaveManager(this.prefs);

  /// Loads SharedPreferences and runs any pending migrations.
  static Future<SaveManager> load() async {
    final save = SaveManager(await SharedPreferences.getInstance());
    await save.migrate();
    return save;
  }

  final SharedPreferences prefs;

  /// Bump when a migration step is added below.
  static const int currentVersion = 3;

  // ---- Keys that already shipped (never rename these) ----
  static const kHighScore = 'yp.highScore';
  static const kGold = 'yp.greasyGold';
  static const kUnlockedWeapons = 'yp.unlockedWeapons';
  static const kEquippedWeapon = 'yp.equippedWeapon';
  static const kBadges = 'yp.badges'; // = unlockedAchievements
  static const kMusic = 'yp.musicVolume'; // = banjoVolume
  static const kSfx = 'yp.sfxVolume'; // = splatVolume
  static const kHaptics = 'yp.haptics'; // = phoneJiggle
  static const kNoShake = 'yp.noShakeMode';
  static const kSeenIntro = 'yp.hasSeenIntro';
  static const kTutorial = 'yp.hasCompletedTutorial';
  static const kNightShift = 'yp.hasUnlockedNightShift';
  static const kHats = 'yp.unlockedHats';
  static const kEquippedHat = 'yp.equippedHat';
  static const kHighestWave = 'yp.highestWave';
  static const kRuns = 'yp.runsCompleted'; // = completedRuns
  static const kRatePrompt = 'yp.ratePromptDone';
  static const kCatPet = 'yp.catPetRewarded';
  static const kAlvieCrown = 'yp.alvieCrowned';
  static const kEndings = 'yp.endingsSeen'; // = unlockedEndings
  static String statKey(String stat) => 'yp.stat.$stat';

  // ---- New keys ----
  static const kVersion = 'yp.saveVersion';
  static const kOutfits = 'yp.unlockedOutfits';
  static const kEquippedOutfit = 'yp.equippedOutfit';
  static const kHandbook = 'yp.handbookDiscoveries';
  static const kDailyDate = 'yp.dailyChallengeDate';
  static const kDailyClaimed = 'yp.dailyChallengeClaimed';
  static const kShiftScores = 'yp.shiftHighScores';
  static const kShakeScale = 'yp.screenShakeScale';
  static const kReducedFlashing = 'yp.reducedFlashing';
  static const kHighVisibility = 'yp.highVisibility';
  static const kReducedMotion = 'yp.reducedMotion';
  static const kModifierScores = 'yp.modifierHighScores';
  static const kActiveModifiers = 'yp.activeModifiers';
  static const kDifficulty = 'yp.difficulty';

  /// Story chapters: the furthest one reached (1-9) and the ones finished.
  static const kChapterReached = 'yp.chapterReached';
  static const kChaptersCleared = 'yp.chaptersCleared';

  /// Settings survive a progress reset.
  static const settingsKeys = {
    kMusic,
    kSfx,
    kHaptics,
    kNoShake,
    kShakeScale,
    kReducedFlashing,
    kReducedMotion,
    kDifficulty,
  };

  // ------------------------------------------------------------------
  // Safe typed primitives
  // ------------------------------------------------------------------

  bool getBool(String key, {bool fallback = false}) {
    final v = prefs.get(key);
    if (v is bool) return v;
    if (v is String) {
      return v == 'true' ? true : (v == 'false' ? false : fallback);
    }
    if (v is int) return v != 0;
    return fallback;
  }

  int getInt(String key, {int fallback = 0}) {
    final v = prefs.get(key);
    if (v is int) return v;
    if (v is double && v.isFinite) return v.round();
    if (v is String) return int.tryParse(v) ?? fallback;
    return fallback;
  }

  double getDouble(String key, {double fallback = 0}) {
    final v = prefs.get(key);
    if (v is double && v.isFinite) return v;
    if (v is int) return v.toDouble();
    if (v is String) {
      final parsed = double.tryParse(v);
      return parsed != null && parsed.isFinite ? parsed : fallback;
    }
    return fallback;
  }

  String? getString(String key) {
    final v = prefs.get(key);
    return v is String ? v : null;
  }

  List<String> getStringList(String key) {
    final v = prefs.get(key);
    if (v is List) return v.whereType<String>().toList();
    if (v is String && v.isNotEmpty) return [v];
    return const [];
  }

  Map<String, int> getIntMap(String key) {
    final raw = getString(key);
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return {
        for (final e in decoded.entries)
          if (e.key is String && e.value is num && (e.value as num).isFinite)
            e.key as String: (e.value as num).round(),
      };
    } on FormatException {
      return {};
    }
  }

  void setBool(String key, bool value) => prefs.setBool(key, value);
  void setInt(String key, int value) => prefs.setInt(key, value);
  void setDouble(String key, double value) => prefs.setDouble(key, value);
  void setString(String key, String value) => prefs.setString(key, value);
  void setStringList(String key, Iterable<String> value) =>
      prefs.setStringList(key, value.toSet().toList());
  void setIntMap(String key, Map<String, int> value) =>
      prefs.setString(key, jsonEncode(value));
  void remove(String key) => prefs.remove(key);

  // ------------------------------------------------------------------
  // Typed fields
  // ------------------------------------------------------------------

  bool get hasSeenIntro => getBool(kSeenIntro);
  set hasSeenIntro(bool v) => setBool(kSeenIntro, v);

  bool get hasCompletedTutorial => getBool(kTutorial);
  set hasCompletedTutorial(bool v) => setBool(kTutorial, v);

  bool get hasUnlockedNightShift => getBool(kNightShift);
  set hasUnlockedNightShift(bool v) => setBool(kNightShift, v);

  int get completedRuns => getInt(kRuns).clamp(0, 0x7fffffff).toInt();
  set completedRuns(int v) => setInt(kRuns, v < 0 ? 0 : v);

  int get greasyGold => getInt(kGold).clamp(0, 0x7fffffff).toInt();
  set greasyGold(int v) => setInt(kGold, v < 0 ? 0 : v);

  List<String> get unlockedEndings => getStringList(kEndings);
  set unlockedEndings(List<String> v) => setStringList(kEndings, v);

  List<String> get unlockedHats => getStringList(kHats);
  set unlockedHats(List<String> v) => setStringList(kHats, v);

  String? get equippedHat => getString(kEquippedHat);
  set equippedHat(String? v) =>
      v == null ? remove(kEquippedHat) : setString(kEquippedHat, v);

  List<String> get unlockedOutfits => getStringList(kOutfits);
  set unlockedOutfits(List<String> v) => setStringList(kOutfits, v);

  String? get equippedOutfit => getString(kEquippedOutfit);
  set equippedOutfit(String? v) =>
      v == null ? remove(kEquippedOutfit) : setString(kEquippedOutfit, v);

  List<String> get unlockedAchievements => getStringList(kBadges);
  set unlockedAchievements(List<String> v) => setStringList(kBadges, v);

  List<String> get handbookDiscoveries => getStringList(kHandbook);
  set handbookDiscoveries(List<String> v) => setStringList(kHandbook, v);

  /// Records a Handbook entry (a target, hazard or ending seen for the first time).
  bool discover(String entry) {
    final all = handbookDiscoveries;
    if (all.contains(entry)) return false;
    handbookDiscoveries = [...all, entry];
    return true;
  }

  String get dailyChallengeDate => getString(kDailyDate) ?? '';
  set dailyChallengeDate(String v) => setString(kDailyDate, v);

  bool get dailyChallengeClaimed => getBool(kDailyClaimed);
  set dailyChallengeClaimed(bool v) => setBool(kDailyClaimed, v);

  /// Rolls the daily challenge over at local midnight (yyyy-mm-dd).
  void refreshDailyChallenge(DateTime now) {
    final today =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    if (dailyChallengeDate == today) return;
    dailyChallengeDate = today;
    dailyChallengeClaimed = false;
  }

  /// Best score per shift ("day" = Waves 1-10, "night" = Night Shift, ...).
  Map<String, int> get shiftHighScores => getIntMap(kShiftScores);
  set shiftHighScores(Map<String, int> v) => setIntMap(kShiftScores, v);

  /// Saves [score] for [shift] if it beats the old best. Returns true on a new best.
  bool recordShiftScore(String shift, int score) {
    final all = shiftHighScores;
    if (score <= (all[shift] ?? 0)) return false;
    all[shift] = score;
    shiftHighScores = all;
    return true;
  }

  /// Best score per shift-modifier combination (see ShiftModifier.keyFor).
  Map<String, int> get modifierHighScores => getIntMap(kModifierScores);

  /// Saves [score] for a modifier combination [key]. True on a new best.
  bool recordModifierScore(String key, int score) {
    final all = modifierHighScores;
    if (score <= (all[key] ?? 0)) return false;
    all[key] = score;
    setIntMap(kModifierScores, all);
    return true;
  }

  /// The modifiers picked on the title screen (remembered between launches).
  List<String> get activeModifiers => getStringList(kActiveModifiers);
  set activeModifiers(List<String> v) => setStringList(kActiveModifiers, v);

  // ---- Settings ----
  double get banjoVolume => getDouble(kMusic, fallback: 0.6).clamp(0.0, 1.0);
  set banjoVolume(double v) => setDouble(kMusic, v.clamp(0.0, 1.0));

  double get splatVolume => getDouble(kSfx, fallback: 1).clamp(0.0, 1.0);
  set splatVolume(double v) => setDouble(kSfx, v.clamp(0.0, 1.0));

  /// Haptics ("Phone Jiggle").
  bool get phoneJiggle => getBool(kHaptics, fallback: true);
  set phoneJiggle(bool v) => setBool(kHaptics, v);

  /// Tap the gun to unclog instead of shaking.
  bool get noShakeMode => getBool(kNoShake);
  set noShakeMode(bool v) => setBool(kNoShake, v);

  /// 0 = no screen shake, 1 = full.
  double get screenShakeScale =>
      getDouble(kShakeScale, fallback: 1).clamp(0.0, 1.0);
  set screenShakeScale(double v) => setDouble(kShakeScale, v.clamp(0.0, 1.0));

  /// Tones down white hit-flashes and the FEVER-DREAM strobe.
  String? get difficulty => getString(kDifficulty);
  set difficulty(String? v) =>
      v == null ? prefs.remove(kDifficulty) : prefs.setString(kDifficulty, v);

  bool get reducedFlashing => getBool(kReducedFlashing);
  set reducedFlashing(bool v) => setBool(kReducedFlashing, v);

  /// Bold outlines on everything you shoot and calmer, dimmer scenery.
  bool get highVisibility => getBool(kHighVisibility);
  set highVisibility(bool v) => setBool(kHighVisibility, v);

  bool get reducedMotion => getBool(kReducedMotion);
  set reducedMotion(bool v) => setBool(kReducedMotion, v);

  // ------------------------------------------------------------------
  // Migration & reset
  // ------------------------------------------------------------------

  int get version => getInt(kVersion);

  /// Upgrades an older save in place. Never deletes progress.
  Future<void> migrate() async {
    var v = version;
    if (v >= currentVersion) return;
    if (v < 1) {
      // v1: normalize anything stored with the wrong type by an old build.
      for (final key in [
        kSeenIntro,
        kTutorial,
        kNightShift,
        kHaptics,
        kNoShake,
      ]) {
        if (prefs.containsKey(key) && prefs.get(key) is! bool) {
          setBool(key, getBool(key, fallback: key == kHaptics));
        }
      }
      for (final key in [kRuns, kGold, kHighScore, kHighestWave]) {
        if (prefs.containsKey(key) && prefs.get(key) is! int) {
          setInt(key, getInt(key));
        }
      }
      v = 1;
    }
    if (v < 2) {
      // v2: endings + shift scores. Anyone who already beat Wave 10 has seen
      // the main ending; their best score becomes their Day Shift record.
      if (hasUnlockedNightShift && !unlockedEndings.contains('justice')) {
        unlockedEndings = [...unlockedEndings, 'justice'];
      }
      final best = getInt(kHighScore);
      if (best > 0 && !shiftHighScores.containsKey('day')) {
        recordShiftScore('day', best);
      }
      v = 2;
    }
    if (v < 3) {
      // v3: story chapters. Nobody loses ground: the furthest original wave
      // becomes the chapter they can resume from, and anyone who has beaten
      // Wave 10 can go straight on to Chapter 5 (the Motel). Night Shift
      // waves (11+) never count, they're a separate mode.
      if (!prefs.containsKey(kChapterReached)) {
        final beat = hasUnlockedNightShift;
        final reached = Chapter.migrated(
          highestWave: getInt(kHighestWave),
          beatOriginal: beat,
        );
        setInt(kChapterReached, reached.number);
        if (beat) {
          setStringList(kChaptersCleared, [
            for (final c in Chapter.values)
              if (!c.isExpansion) c.name,
          ]);
        }
      }
      v = 3;
    }
    setInt(kVersion, v);
  }

  /// Wipes all progress back to a brand-new save. Settings are kept.
  /// Only called from the confirmed "Reset All Progress" action in Settings.
  Future<void> resetAllProgress() async {
    final doomed = prefs
        .getKeys()
        .where((k) => k.startsWith('yp.') && !settingsKeys.contains(k))
        .toList();
    for (final key in doomed) {
      await prefs.remove(key);
    }
    setInt(kVersion, currentVersion);
  }
}
